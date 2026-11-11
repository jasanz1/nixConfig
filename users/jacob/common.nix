# Shared Home Manager settings for Jacob, used on both NixOS hosts and
# non-NixOS machines (e.g. the work laptop).
{ config, pkgs, lib, ... }:

{
  home.sessionPath = [
    "$HOME/.cargo/bin"
  ];

  programs = {
    fzf = {
      enable = true;
      enableFishIntegration = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
    };
    bash = {
      enable = true;
      enableCompletion = true;
      shellAliases = {
        config = "cd ~/.config/";
        cat = "bat";
        grep = "rg";
        ls = "exa";
        tree = "exa --tree";
        find = "fd";
      };
    };
    bat.enable = true;
    eza.enable = true;
    ripgrep.enable = true;
    fd.enable = true;

    # Let Home Manager install and manage itself.
    home-manager.enable = true;
  };
}
