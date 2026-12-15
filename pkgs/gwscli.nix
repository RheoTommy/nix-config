# Official Google Workspace CLI (`gwscli`).
#
# Upstream distributes a single unversioned prebuilt binary URL rather than
# tagged releases, so `version` and `hash` stay pinned until refreshed. The
# Bump gwscli step of .github/workflows/update.yml checks the binary hash
# weekly and updates both fields when upstream publishes a new build.
{
  lib,
  stdenvNoCC,
  fetchurl,
  makeBinaryWrapper,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "gwscli";
  version = "1.0.21.1044502611";

  src = fetchurl {
    url = "https://dl.google.com/workspace-cli/linux/gwscli";
    hash = "sha256-f1Ph42dUeLXsVRxBcds+t1a8qaPNaLFAw8oUxDTdZgQ=";
  };

  dontUnpack = true;

  nativeBuildInputs = [
    makeBinaryWrapper
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/gwscli
    # Fix telemetry off in the wrapper so it does not depend on local state in
    # ~/.config/gwscli/config.json.
    wrapProgram $out/bin/gwscli --set GWSCLI_TELEMETRY_ENABLED 0
    # Unpack the embedded agent skills so agent-config can link to the profile
    # output and stay in lockstep with binary updates.
    mkdir -p $out/share/gwscli/skills
    HOME="$TMPDIR" XDG_CONFIG_HOME="$TMPDIR/.config" \
      $out/bin/gwscli skills install --dir "$out/share/gwscli/skills"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    version_output=$(HOME="$TMPDIR" XDG_CONFIG_HOME="$TMPDIR/.config" $out/bin/gwscli version)
    [[ "$version_output" == *"${finalAttrs.version}"* ]]
    logging_output=$(HOME="$TMPDIR" XDG_CONFIG_HOME="$TMPDIR/.config" $out/bin/gwscli logging status)
    [[ "$logging_output" == *"disabled"* ]]
    test -f "$out/share/gwscli/skills/gwscli/SKILL.md"
    runHook postInstallCheck
  '';

  meta = {
    description = "Official Google Workspace CLI for AI agents and developers";
    homepage = "https://developers.google.com/workspace/guides/workspace-cli";
    changelog = "https://developers.google.com/workspace/cli/release-notes";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "gwscli";
  };
})
