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
        "PATH=${lib.makeBinPath [ pkgs.git pkgs.gh pkgs.gitleaks pkgs.openssh ]}"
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

        echo "Security scan passed."

        status=0

        echo "Synchronising to local Git storage..."
        if ! GIT_SSH_COMMAND="ssh -i $HOME/.ssh/nixos-config-sync -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=10" \
          git push --no-follow-tags --recurse-submodules=no \
            ssh://nixos-config-git@10.44.7.247/var/lib/nixos-config-git/nixos-config.git \
            "$tip:refs/heads/main"; then
          echo "Local synchronisation failed." >&2
          status=1
        fi

        echo "Synchronising to GitHub..."
        if ! git push --no-follow-tags --recurse-submodules=no \
          https://github.com/tidley/nixos-config.git \
          "$tip:refs/heads/main"; then
          echo "GitHub synchronisation failed." >&2
          status=1
        fi

        if [ "$status" -ne 0 ]; then
          exit "$status"
        fi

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
