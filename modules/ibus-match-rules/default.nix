{ ... }:

{
  # Patch only the daemon/plugin bundle. Overriding pkgs.ibus globally would
  # unnecessarily rebuild GTK and other reverse dependencies.
  nixpkgs.overlays = [
    (_final: prev: {
      ibus-with-plugins = prev.ibus-with-plugins.override {
        ibus = prev.callPackage ./package.nix { };
      };
    })
  ];
}
