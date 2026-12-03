{ ... }:

{
  home.username = "tom";
  home.homeDirectory = "/home/tom";
  home.stateVersion = "26.05";

  imports = [
    ./hermes.nix
    ./shared.nix
    ./gnome.nix
    ./mime.nix
    ./extensions.nix
    ./bash.nix
    ./git.nix
    ./autostart.nix
  ];
}
