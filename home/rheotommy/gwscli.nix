# Official Google Workspace CLI (`gwscli`) for Gmail, Calendar, Tasks, Drive,
# Docs, Sheets, Slides, Chat, and People.
{
  inputs,
  pkgs,
  ...
}:

{
  # `gwscli` does not read the Google Cloud Console JSON directly:
  # `gwscli auth setup --oauth_client_file=<path>` imports `client_id` and
  # `client_secret` into `~/.config/gwscli/client_credentials.json`. Keep the
  # Console JSON in `/var/lib/op-secrets/gwscli-client-secret` via `opSecrets`
  # instead of symlinking it into XDG config.
  home.packages = [
    inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.gwscli
  ];
}
