# Runs Home Assistant, which controls the SwitchBot devices in the room, and
# serves its web UI to the tailnet only.
{
  config,
  lib,
  options,
  ...
}:

let
  tailscale = lib.getExe config.services.tailscale.package;
  port = 8123;
  entities = {
    light = "light.sirinkuraito";
    airConditioner = "climate.eakon";
  };
  uiFiles = {
    automation = "automations.yaml";
    script = "scripts.yaml";
    scene = "scenes.yaml";
  };
in
{
  services.home-assistant = {
    enable = true;
    # The ceiling light is a Ceiling Light Pro, which the Bluetooth integration
    # does not support, so it goes through SwitchBot's cloud instead.
    extraComponents = options.services.home-assistant.extraComponents.default ++ [
      "switchbot"
      "switchbot_cloud"
    ];
    # No http section: Home Assistant ignores it after a one-time import,
    # which reverts unless confirmed in the web UI. The firewall keeps the
    # default port closed to the LAN.
    config = {
      default_config = { };
      # The web UI's editors save to these files, but the configuration.yaml
      # generated here would not load them. The " ui" suffix keeps the plain
      # keys free for ones declared in Nix.
      "automation ui" = "!include ${uiFiles.automation}";
      "script ui" = "!include ${uiFiles.script}";
      "scene ui" = "!include ${uiFiles.scene}";
      # Restates the module's dashboard to name it after the room: the
      # module's "Overview" is already the name of the built-in one.
      lovelace.dashboards.nixos-lovelace = {
        mode = "yaml";
        filename = "ui-lovelace.yaml";
        title = "寝室";
        icon = "mdi:bed";
        show_in_sidebar = true;
      };
    };
    lovelaceConfig = {
      title = "寝室";
      views = [
        {
          title = "寝室";
          path = "bedroom";
          type = "sections";
          max_columns = 2;
          sections = [
            {
              type = "grid";
              cards = [
                {
                  type = "heading";
                  heading = "照明";
                }
                {
                  type = "tile";
                  entity = entities.light;
                  name = "シーリングライト";
                  tap_action.action = "toggle";
                  icon_tap_action.action = "toggle";
                  features_position = "bottom";
                  features = [
                    { type = "light-brightness"; }
                    { type = "light-color-temp"; }
                  ];
                  grid_options.columns = "full";
                }
              ];
            }
            {
              type = "grid";
              cards = [
                {
                  type = "heading";
                  heading = "エアコン";
                }
                {
                  type = "thermostat";
                  entity = entities.airConditioner;
                  name = "エアコン";
                  features = [
                    {
                      type = "climate-hvac-modes";
                      style = "icons";
                      hvac_modes = [
                        "off"
                        "heat_cool"
                        "cool"
                        "dry"
                        "heat"
                        "fan_only"
                      ];
                    }
                    {
                      type = "climate-fan-modes";
                      style = "icons";
                      fan_modes = [
                        "auto"
                        "low"
                        "medium"
                        "high"
                      ];
                    }
                  ];
                  grid_options.columns = "full";
                }
              ];
            }
          ];
        }
      ];
    };
  };

  # Home Assistant fails to load an include whose file is missing. "f" creates
  # each file only once, so what the web UI saves there stays.
  systemd.tmpfiles.settings.home-assistant-ui = lib.mapAttrs' (
    domain: file:
    lib.nameValuePair "${config.services.home-assistant.configDir}/${file}" {
      f = {
        user = "hass";
        group = "hass";
        mode = "0644";
        # What Home Assistant itself writes when it creates these files.
        argument = lib.optionalString (domain == "automation") "[]";
      };
    }
  ) uiFiles;

  systemd.services.tailscale-serve-home-assistant = {
    description = "Serve Home Assistant to the tailnet";
    after = [ "tailscaled.service" ];
    wants = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    # TCP behind Tailscale's TLS rather than an HTTPS proxy: a proxy adds
    # X-Forwarded-For, which Home Assistant rejects unless the web UI is set up
    # for proxies. Not 8123, which Home Assistant holds on every address.
    script = ''
      ${tailscale} wait --timeout=2m
      ${tailscale} serve --bg --yes --tls-terminated-tcp=8124 tcp://127.0.0.1:${toString port}
    '';
  };
}
