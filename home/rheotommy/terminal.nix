# Terminal multiplexer clients (herdr and herdr-core), configuration, and shell
# integration. Persistent server hosting lives in the herdr-server NixOS module.
{
  inputs,
  lib,
  pkgs,
  ...
}:

let
  inherit (pkgs.stdenv.hostPlatform) system;
  herdr = inputs.llm-agents.packages.${system}.herdr;
  herdrCore = inputs.llm-agents.packages.${system}.herdr-core;
  needsAction = inputs.herdr-needs-action.packages.${system}.default;
in
{
  home.packages = [
    herdr
    herdrCore
  ];
  xdg.configFile."herdr/config.toml".source = ./config/herdr.toml;
  xdg.configFile."herdr-core/config.toml".source = ./config/herdr-core.toml;

  # herdr keeps its plugin registry in a file it rewrites itself, so the
  # plugin is linked with herdr's CLI rather than placed as a file. herdr
  # records the resolved store path, so every switch links it again.
  home.activation.linkHerdrNeedsAction = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run --quiet ${lib.getExe herdr} plugin link ${needsAction}/${needsAction.pluginPath}
  '';

  # jj leaves git's HEAD detached, so herdr's branch token stays empty in jj
  # repositories.
  programs.fish.functions.__herdr_report_jj = {
    onEvent = "fish_prompt";
    body = ''
      set -q HERDR_WORKSPACE_ID; or return
      set -l bookmark (jj log --ignore-working-copy --no-graph -r 'latest(::@ & bookmarks())' \
        -T 'local_bookmarks.map(|b| b.name()).join(" ")' 2>/dev/null)
      if test -n "$bookmark"
        herdr workspace report-metadata $HERDR_WORKSPACE_ID --source user:jj --token jj=$bookmark &>/dev/null &
      else
        herdr workspace report-metadata $HERDR_WORKSPACE_ID --source user:jj --clear-token jj &>/dev/null &
      end
      disown
    '';
  };

  # Workaround for https://github.com/herdrdev/herdr/issues/6366: fresh herdr
  # panes answer DECRQSS cursor-style queries with steady block (2), so TUIs
  # such as yazi leave the host cursor as a block on exit. Not patched in
  # herdr itself so we keep llm-agents' prebuilt binary cache. Remove once the
  # upstream fix lands in llm-agents.
  programs.fish.functions.__herdr_reset_cursor = {
    onEvent = "fish_postexec";
    body = ''
      set -q HERDR_WORKSPACE_ID; or return
      test -t 1; or return
      printf '\e[0 q'
    '';
  };
}
