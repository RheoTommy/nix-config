# The interactive fish shell and the tools that hook into it.
{
  config,
  lib,
  pkgs,
  ...
}:

{
  # The login shell itself is set by NixOS. Enabling it here as well lets the
  # Home Manager modules below add their fish integration.
  programs.fish = {
    enable = true;
    # Inside herdr or SSH the terminal in front of the user may be on another
    # machine, where wl-copy cannot reach. OSC 52 asks that terminal to copy;
    # herdr forwards it to its attached clients.
    functions.clip.body = ''
      if set -q HERDR_WORKSPACE_ID; or set -q SSH_TTY
        # A command substitution would not see the function's stdin.
        base64 -w0 | read -l data
        printf '\e]52;c;%s\a' $data >/dev/tty
      else
        wl-copy
      end
    '';

    # An abbreviation, not a function or an alias: `switch` is a fish keyword,
    # which neither can be named after. The function makes it expand only in a
    # checkout or a gwq worktree of this repository, so that the keyword still
    # works everywhere else.
    shellAbbrs.switch.function = "__nix_config_switch";
    functions.__nix_config_switch = ''
      string match -qr '/nix-config(/|$)' -- $PWD; or return 1
      # Asks for the password first, not after the build.
      echo 'sudo -v && nh os switch .'
    '';
  };

  programs.starship = {
    enable = true;
    # The catppuccin-powerline preset that ships with starship, in the flavor
    # that theme.nix picks. Not catppuccin.starship: the preset sets a palette
    # of its own, which conflicts with the one that module sets.
    settings =
      lib.recursiveUpdate
        (builtins.fromTOML (
          builtins.readFile "${pkgs.starship}/share/starship/presets/catppuccin-powerline.toml"
        ))
        {
          palette = "catppuccin_${config.catppuccin.flavor}";
          # The preset has no NixOS icon, so starship would fall back to an
          # emoji whose width varies between terminals and breaks the prompt.
          os.symbols.NixOS = " ";
          # Start commands on a line of their own instead of after the segments.
          line_break.disabled = false;
        };
  };

  # Ctrl-R searches history, Ctrl-T inserts a path, and Alt-C changes directory.
  programs.fzf.enable = true;

  # Replaces ls with eza, which adds icons and each file's git status.
  programs.eza = {
    enable = true;
    icons = "auto";
    git = true;
  };

  # Loads a project's .envrc on entering its directory. nix-direnv caches
  # `use flake` environments so entering them stays fast.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    config.global.hide_env_diff = true;
  };

  # Runtimes for existing projects come from each project's mise.toml. No
  # global tool versions are declared here.
  programs.mise = {
    enable = true;
    globalConfig.settings = {
      # Use prebuilt runtimes. NixOS lacks the headers and libraries a source
      # build expects, while nix-ld lets the prebuilt binaries run.
      all_compile = false;
      python.compile = false;
    };
  };

  home.sessionVariables.EDITOR = "micro";
}
