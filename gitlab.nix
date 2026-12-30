{ config, lib, pkgs, site, ... }:
let
  host = site.gitlab.address or "gitlab.test";
  backup = site.backup.address or "10.0.2.2";
  port = if site ? backup then 22 else 2223;
  keys = "/var/lib/gitlab-keys";
  inherit (config.services.gitlab) user group;
in {
  services.gitlab = {
    enable = true;
    inherit host;
    port = 8080;
    initialRootPasswordFile = "${keys}/root";
    secrets = {
      secretFile = "${keys}/secret";
      dbFile = "${keys}/db";
      otpFile = "${keys}/otp";
      jwsFile = "${keys}/jws";
      activeRecordPrimaryKeyFile = "${keys}/primary";
      activeRecordDeterministicKeyFile = "${keys}/deterministic";
      activeRecordSaltFile = "${keys}/salt";
    };
    backup = {
      startAt = "02:00";
      keepTime = 172800;
    };
  };

  systemd.services.gitlab-sidekiq.after = [ "gitlab.service" ];
  systemd.services.postgresql.serviceConfig.TimeoutSec = lib.mkForce 600;

  systemd.services.gitlab-keys = {
    requiredBy = [ "gitlab-config.service" ];
    before = [ "gitlab-config.service" ];
    path = [ pkgs.openssl ];
    serviceConfig = {
      Type = "oneshot";
      User = user;
      Group = group;
      StateDirectory = "gitlab-keys";
      StateDirectoryMode = "0700";
      WorkingDirectory = keys;
      UMask = "0077";
    };
    script = ''
      for key in root secret db otp primary deterministic salt jws; do
        if test -s "$key"; then continue; fi
        case "$key" in
          jws) openssl genrsa 3072 ;;
          primary|deterministic|salt) openssl rand -hex 16 ;;
          *) openssl rand -hex 64 ;;
        esac > "$key.tmp"
        mv "$key.tmp" "$key"
      done
    '';
  };

  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    clientMaxBodySize = "0";
    virtualHosts.${host} = {
      listen = [ { addr = "0.0.0.0"; port = 8080; } ];
      locations."/" = {
        proxyPass = "http://unix:/run/gitlab/gitlab-workhorse.socket";
        proxyWebsockets = true;
        extraConfig = "proxy_read_timeout 300s;";
      };
    };
  };
  networking.firewall.allowedTCPPorts = [ 8080 ];

  systemd.services.gitlab-backup = {
    path = [ pkgs.age pkgs.gnutar pkgs.openssh pkgs.findutils pkgs.gnused ];
    serviceConfig.Type = "oneshot";
    serviceConfig.LoadCredential = "upload:/etc/backup/upload";
    postStart = ''
      set -euo pipefail
      cd ${config.services.gitlab.backup.path}
      latest=$(find . -maxdepth 1 -name '*_gitlab_backup.tar' -printf '%T@ %f\n' | sort -nr | sed -n '1s/^[^ ]* //p')
      test -s "$latest"
      bundle=$(mktemp)
      trap 'rm -f "$bundle"' EXIT
      tar -cf - "$latest" -C /var/lib gitlab-keys | age -R /etc/backup/recipient > "$bundle"
      digest=$(sha256sum "$bundle" | cut -d' ' -f1)
      ssh -o BatchMode=yes -o IdentitiesOnly=yes -i "$CREDENTIALS_DIRECTORY/upload" -o StrictHostKeyChecking=yes -o UserKnownHostsFile=/etc/backup/known_hosts -p ${toString port} archive@${backup} "$digest" < "$bundle"
    '';
  };
  systemd.timers.gitlab-backup.timerConfig.Persistent = true;
}
