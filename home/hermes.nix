{ pkgs, ... }:

{
  home.sessionPath = [ "$HOME/.local/bin" ];

  home.packages = [
    (pkgs.writeShellScriptBin "hermes-remote" ''
      set -euo pipefail

      unset HERMES_DESKTOP_REMOTE_URL
      unset HERMES_DESKTOP_REMOTE_TOKEN

      export SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt

      exec "$HOME/.hermes/hermes-agent/apps/desktop/release/linux-unpacked/Hermes" --disable-setuid-sandbox
    '')
  ];

  xdg.desktopEntries."com.nousresearch.hermes" = {
    name = "Hermes";
    comment = "Hermes Desktop";
    exec = "/etc/profiles/per-user/tom/bin/hermes-remote";
    icon = "hermes";
    settings.StartupWMClass = "com.nousresearch.hermes";
    terminal = false;
    categories = [ "Development" "Utility" ];
  };
}
