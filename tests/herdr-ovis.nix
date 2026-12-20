# Boots the herdr-server module alongside terminal.nix and checks that Ovis
# can reach herdr and attach to one of its panes.
{ inputs, pkgs }:

pkgs.testers.runNixOSTest {
  name = "herdr-ovis";

  node.specialArgs = { inherit inputs; };

  nodes.machine = {
    imports = [
      ../modules/nixos/home-manager-integration
      ../modules/nixos/herdr-server
    ];

    herdrServer.user = "alice";

    users.users.alice.isNormalUser = true;
    home-manager.users.alice = {
      imports = [ ../home/rheotommy/terminal.nix ];
      home.stateVersion = "26.05";
    };

    environment.systemPackages = [
      pkgs.curl
      (pkgs.python3.withPackages (ps: [ ps.websockets ]))
    ];
  };

  testScript = ''
    import json

    # The user units exist only once activation has linked them; waiting on
    # them earlier sees an inactive unit with no job and fails at once.
    machine.wait_for_unit("home-manager-alice.service")
    machine.wait_for_unit("herdr.service", "alice")
    machine.wait_for_unit("ovis.service", "alice")
    machine.wait_for_open_port(7317)

    # Ovis answers 200 only after a ping to herdr succeeds.
    health = json.loads(machine.succeed("curl -sSf http://127.0.0.1:7317/api/health"))
    print(health)
    assert health["ok"] is True, health
    assert isinstance(health["herdr"]["protocol"], int), health
    assert health["herdr"]["terminal_attach"] is True, health

    machine.succeed("curl -sSf http://127.0.0.1:7317/ | grep -q '<div id=\"root\"'")

    # Ovis keeps its state in the unit's state directory. Not a test that the
    # directory exists: systemd creates it whether or not Ovis is told of it.
    machine.succeed("test -n \"$(ls -A /home/alice/.local/state/ovis)\"")

    created = json.loads(machine.succeed("su - alice -c 'herdr workspace create'"))
    pane = created["result"]["root_pane"]["pane_id"]
    machine.succeed(f"python3 ${./ovis-attach.py} ws://127.0.0.1:7317/ws {pane}")

    # Verify the parallel herdr-core Ovis instance boots, starts herdr-core on
    # demand, and attaches to a live hc terminal.
    machine.wait_for_unit("ovis-herdr-core.service", "alice")
    machine.wait_for_unit("hc-needs-action.service", "alice")
    machine.wait_for_open_port(7327)

    hc_health = json.loads(machine.succeed("curl -sSf http://127.0.0.1:7327/api/health"))
    print(hc_health)
    assert hc_health["ok"] is True, hc_health
    assert hc_health["herdr"]["runtime"] == "herdr-core", hc_health
    assert hc_health["herdr"]["terminal_attach"] is True, hc_health

    machine.succeed("curl -sSf http://127.0.0.1:7327/ | grep -q '<div id=\"root\"'")
    machine.succeed("test -n \"$(ls -A /home/alice/.local/state/ovis-herdr-core)\"")

    machine.succeed("su - alice -c 'hc run --bg --name ovis-test'")
    hc_session = json.loads(machine.succeed("curl -sSf http://127.0.0.1:7327/api/session"))
    hc_pane = hc_session["snapshot"]["panes"][0]["pane_id"]
    machine.succeed(f"python3 ${./ovis-attach.py} ws://127.0.0.1:7327/ws {hc_pane}")
  '';
}
