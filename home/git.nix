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
    Unit.Description = "Push committed NixOS configuration to GitHub";
    Service = {
      Type = "oneshot";
      Environment = [
        "PATH=${lib.makeBinPath [ pkgs.git pkgs.gh ]}"
        "GIT_TERMINAL_PROMPT=0"
        "GH_PROMPT_DISABLED=1"
      ];
      ExecStart = "${pkgs.git}/bin/git -C %h/nixos-config push --no-follow-tags --recurse-submodules=no https://github.com/tidley/nixos-config.git refs/heads/main:refs/heads/main";
      TimeoutStartSec = "2min";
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
