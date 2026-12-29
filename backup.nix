{ pkgs, ... }:
let
  receive = pkgs.writeShellApplication {
    name = "receive-backup";
    runtimeInputs = [ pkgs.coreutils ];
    text = builtins.readFile ./receive.sh;
  };
in {
  users.groups.archive = {};
  users.users.archive = {
    isSystemUser = true;
    group = "archive";
    home = "/srv/backups";
    createHome = true;
    homeMode = "0700";
    shell = pkgs.bashInteractive;
  };

  services.openssh.authorizedKeysFiles = [ "/etc/backup-keys/%u" ];
  services.openssh.extraConfig = ''
    Match User archive
      ForceCommand ${receive}/bin/receive-backup
      DisableForwarding yes
      PermitTTY no
      PermitUserRC no
    Match all
  '';

  systemd.services.prune-backups = {
    startAt = "04:00";
    serviceConfig = {
      Type = "oneshot";
      User = "archive";
      ExecStart = "${pkgs.findutils}/bin/find /srv/backups -type f -name *.tar.age -mtime +29 -delete";
    };
  };
}
