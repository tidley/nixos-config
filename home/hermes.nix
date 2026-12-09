{ pkgs, ... }:

{
  home.sessionPath = [ "$HOME/.local/bin" ];

  systemd.user.services.hermes-tunnel = {
    Unit = {
      Description = "Hermes remote SSH tunnel";
      StartLimitIntervalSec = 0;
    };

    Service = {
      Type = "simple";
      ExecStart = "${pkgs.openssh}/bin/ssh -NT -o ControlMaster=no -o ControlPath=none -o ControlPersist=no -o ForkAfterAuthentication=no -o ExitOnForwardFailure=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o ConnectTimeout=10 -o BatchMode=yes -o StrictHostKeyChecking=yes -L 127.0.0.1:19119:127.0.0.1:9119 devbox";
      Restart = "always";
      RestartSec = "5s";
    };
  };

  home.packages = [
    (pkgs.writeShellScriptBin "hermes-remote" ''
      set -euo pipefail

      PORT=19119

      ${pkgs.systemd}/bin/systemctl --user start hermes-tunnel.service

      READY=0

      for attempt in $(${pkgs.coreutils}/bin/seq 1 30); do
        if ${pkgs.curl}/bin/curl --noproxy '*' \
            -fsS --max-time 2 \
            "http://127.0.0.1:$PORT/api/status" |
            ${pkgs.jq}/bin/jq -e '.version | type == "string"' >/dev/null; then
          READY=1
          break
        fi
        ${pkgs.coreutils}/bin/sleep 1
      done

      if [ "$READY" -ne 1 ]; then
        echo "Hermes remote backend unavailable" >&2
        exit 1
      fi

      export HERMES_DESKTOP_REMOTE_TOKEN
      HERMES_DESKTOP_REMOTE_TOKEN="$(${pkgs.openssh}/bin/ssh \
        -o BatchMode=yes \
        -o ConnectTimeout=10 \
        devbox 'cat ~/.hermes/webapp/session-token')"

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
