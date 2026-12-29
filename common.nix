{
  system.stateVersion = "26.05";
  boot.initrd.availableKernelModules = [ "virtio_pci" "virtio_blk" ];
  boot.loader.grub.enable = true;
  boot.kernelParams = [ "console=ttyS0" ];
  networking.useDHCP = true;

  disko.devices.disk.system = {
    device = "/dev/vda";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        bios = { size = "1M"; type = "EF02"; };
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
