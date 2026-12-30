{ config, site, ... }:
let
  disk = site.${config.networking.hostName} or {};
  efi = disk.efi or false;
in {
  system.stateVersion = "26.05";
  boot.initrd.availableKernelModules = [ "virtio_pci" "virtio_blk" "virtio_scsi" "sd_mod" "ahci" "nvme" "vmw_pvscsi" "hv_storvsc" ];
  boot.loader.grub.enable = !efi;
  boot.loader.systemd-boot.enable = efi;
  boot.loader.efi.canTouchEfiVariables = false;
  boot.kernelParams = [ "console=ttyS0" ];
  networking.useDHCP = true;

  disko.devices.disk.system = {
    device = disk.device or "/dev/vda";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        ${if efi then "esp" else "bios"} = if efi then {
          size = "512M";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        } else { size = "1M"; type = "EF02"; };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "prohibit-password";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };
}
