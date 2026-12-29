{ modulesPath, pkgs, targets, ... }:
let
  installer = pkgs.fetchurl {
    url = "https://github.com/nix-community/nixos-images/releases/download/nixos-26.05/nixos-kexec-installer-noninteractive-x86_64-linux.tar.gz";
    sha256 = "6accdc47af6fe9e3c2f1b18035cdee87d58c87c05f130e2fe63134b4884216bc";
  };
  targetFiles = name:
    let build = targets.${name}.config.system.build;
    in {
      "lab/${name}/disko".source = build.diskoScript;
      "lab/${name}/system".source = build.toplevel;
    };
in
{
  imports = [ (modulesPath + "/virtualisation/qemu-vm.nix") ];
  system.stateVersion = "26.05";
  networking.hostName = "controller";
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  environment.systemPackages = with pkgs; [ nixos-anywhere git curl jq ];

  environment.etc = targetFiles "backup" // targetFiles "gitlab" // {
    "lab/installer.tar.gz".source = installer;
  };

  virtualisation = {
    memorySize = 8192;
    cores = 2;
    diskSize = 16384;
    writableStoreUseTmpfs = false;
    forwardPorts = [{
      from = "host";
      host.address = "127.0.0.1";
      host.port = 2224;
      guest.port = 22;
    }];
  };

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "prohibit-password";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };
  systemd.services.sshd = {
    unitConfig.RequiresMountsFor = "/tmp/shared";
    preStart = ''
      install -Dm600 /tmp/shared/controller.pub /root/.ssh/authorized_keys
    '';
  };
}
