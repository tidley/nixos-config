{ lib, pkgs, ... }:

{
  programs.git = {
    enable = true;

    settings = {
      user = {
        name = "Tom Dwyer";
        email = "tom@tomdwyer.co.uk";
      };

      init.defaultBranch = "main";

      credential."https://github.com".helper = [
        ""
        "!gh auth git-credential"
      ];

      credential."https://gist.github.com".helper = [
        ""
        "!gh auth git-credential"
      ];
    };
  };

  systemd.user.services.nixos-config-sync = {
    Unit.Description = "Security-checked NixOS configuration sync to GitHub";

    Service = {
      Type = "oneshot";
      WorkingDirectory = "%h/nixos-config";

      Environment = [
        "PATH=${lib.makeBinPath [ pkgs.git pkgs.gh pkgs.gitleaks ]}"
        "GIT_TERMINAL_PROMPT=0"
        "GH_PROMPT_DISABLED=1"
        "GIT_NO_REPLACE_OBJECTS=1"
      ];

      ExecStart = "${pkgs.writeShellScript "nixos-config-sync" ''
        set -euo pipefail

        tip="$(git rev-parse --verify refs/heads/main)"

        if [ "$(git rev-parse --is-shallow-repository)" != false ]; then
          echo "Sync refused: repository history is incomplete."
          exit 1
        fi

        if [ -e .gitleaksignore ] || [ -L .gitleaksignore ]; then
          echo "Sync refused: Gitleaks ignore file requires manual review."
          exit 1
        fi

        echo "Scanning committed configuration for secrets..."

        gitleaks git \
          --redact=100 \
          --no-banner \
          --ignore-gitleaks-allow \
          --exit-code=1 \
          --config ${pkgs.writeText "nixos-gitleaks.toml" "[extend]\nuseDefault = true\n"} \
          --log-opts="--full-history -m --root --no-ext-diff --no-textconv $tip" .

        echo "Security scan passed. Synchronising to GitHub..."

        git push --no-follow-tags --recurse-submodules=no \
          https://github.com/tidley/nixos-config.git \
          "$tip:refs/heads/main"

        echo "Synchronisation complete."
      ''}";

      TimeoutStartSec = "5min";
    };
  };

  systemd.user.timers.nixos-config-sync = {
    Unit.Description = "Sync committed NixOS configuration daily";
    Timer = {
      OnCalendar = "daily";
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
