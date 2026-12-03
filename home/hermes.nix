{ pkgs, ... }:

{
  home.sessionPath = [ "$HOME/.local/bin" ];

  home.packages = [
    (pkgs.writeShellScriptBin "hermes-remote" ''
      set -euo pipefail

      PORT=19119
      SOCKET="$HOME/.ssh/hermes-desktop.sock"

      if ! ${pkgs.openssh}/bin/ssh -S "$SOCKET" -O check devbox 2>/dev/null; then
        ${pkgs.openssh}/bin/ssh -fN -M -S "$SOCKET" \
          -o ExitOnForwardFailure=yes \
          -o ServerAliveInterval=15 \
          -o ServerAliveCountMax=3 \
          -o ConnectTimeout=10 \
          -o BatchMode=yes \
          -L "127.0.0.1:$PORT:127.0.0.1:9119" \
          devbox
      fi

      export HERMES_DESKTOP_REMOTE_TOKEN
      HERMES_DESKTOP_REMOTE_TOKEN="$(${pkgs.openssh}/bin/ssh -o BatchMode=yes devbox 'cat ~/.hermes/webapp/session-token')"
      test -n "$HERMES_DESKTOP_REMOTE_TOKEN"

      export HERMES_DESKTOP_REMOTE_URL="http://127.0.0.1:$PORT"
      export SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt

      exec "$HOME/.hermes/hermes-agent/apps/desktop/release/linux-unpacked/Hermes" --disable-setuid-sandbox
    '')
  ];

  xdg.desktopEntries."com.nousresearch.hermes" = {
    name = "Hermes";
    comment = "Connect to Hermes Agent on devbox";
    exec = "/etc/profiles/per-user/tom/bin/hermes-remote";
    icon = "hermes";
    settings.StartupWMClass = "com.nousresearch.hermes";
    terminal = false;
    categories = [ "Development" "Utility" ];
  };
}
