# `agyp` and `agyw` run agy on the personal and the work Gemini API key, which
# are files that op-secrets writes.
{
  osConfig,
  pkgs,
  ...
}:

let
  # Runs agy on a Gemini API key instead of the signed-in subscription. The
  # provider is set for the one session, not in settings.json, which would
  # move plain `agy` off the subscription too. The key comes from a file
  # rather than `op run`, which needs the desktop app to approve it and so
  # fails over SSH.
  agyWithKey =
    name: secret:
    pkgs.writeShellApplication {
      inherit name;
      text = ''
        GEMINI_API_KEY=$(< ${osConfig.opSecrets.files.${secret}.path})
        export GEMINI_API_KEY
        exec agy --settings '{"modelProvider":"gemini"}' "$@"
      '';
    };
in
{
  home.packages = [
    (agyWithKey "agyp" "gemini-api-key-personal")
    (agyWithKey "agyw" "gemini-api-key-work")
  ];
}
