{ pkgs, ... }:

{
  # IVPN owns its routes, firewall and mutable per-account WireGuard credentials.
  # See VPN-RELIABILITY.md for the diagnosed handshake failure and recovery.
  services.ivpn.enable = true;

  environment.systemPackages = with pkgs; [
    ivpn
    ivpn-ui
  ];
}
