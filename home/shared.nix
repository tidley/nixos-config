{ pkgs, ... }:

{
  home.packages = [
    pkgs.sshfs

    (pkgs.writeShellScriptBin "shared-mount" ''
      systemctl --user start shared-devbox.service
    '')

    (pkgs.writeShellScriptBin "shared-unmount" ''
      systemctl --user stop shared-devbox.service
    '')
  ];

  systemd.user.services.shared-devbox = {
    Unit = {
      Description = "Devbox shared directory (SSHFS)";
      StartLimitIntervalSec = 0;
    };

    Service = {
      Type = "simple";
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p %h/Shared";
      ExecStart = "${pkgs.sshfs}/bin/sshfs -f devbox:Shared %h/Shared -o idmap=user,reconnect,ServerAliveInterval=15,ServerAliveCountMax=3,ConnectTimeout=10,BatchMode=yes,StrictHostKeyChecking=yes";
      ExecStop = "/run/wrappers/bin/fusermount3 -u %h/Shared";
      Restart = "always";
      RestartSec = 30;
    };

    Install.WantedBy = [ "default.target" ];
  };
}
