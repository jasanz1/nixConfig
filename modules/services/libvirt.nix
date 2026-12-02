# Libvirt/KVM virtualization module
{ config, lib, pkgs, ... }:

{
  options.modules.services.libvirt.enable = lib.mkEnableOption "Libvirt/KVM virtualization";

  config = lib.mkIf config.modules.services.libvirt.enable {
    virtualisation.libvirtd = {
      enable = true;
      qemu = {
        package = pkgs.qemu_kvm;
        swtpm.enable = true;
      };
    };

    programs.virt-manager.enable = true;

    # USB redirection for SPICE/virt-manager
    virtualisation.spiceUSBRedirection.enable = true;
  };
}
