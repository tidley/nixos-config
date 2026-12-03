{ pkgs, ... }:

{
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

programs.nix-ld = {
  enable = true;

  libraries = with pkgs; [
    # Electron / Chromium runtime compatibility
    alsa-lib
    at-spi2-atk
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gtk3
    gtk4
    nss
    nspr
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxkbfile
    pango
    pciutils
    libnotify
    pipewire
    libsecret
    libpulseaudio
    speechd-minimal
    libdrm
    libgbm
    libxkbcommon
    libxshmfence
    libGL
    vulkan-loader
  ];
};
  users.users.tom.extraGroups = [
    "dialout"
  ];

  environment.systemPackages = with pkgs; [
    android-tools
    git
    gh
    git-filter-repo
    vscode
    gcc
    clang
    gnumake
    cmake
    flutter
    ninja
    pkg-config
    nodejs
    pnpm
    typescript
    go
    rustup
    python3
    jdk
    protobuf
    openssl
    curl
    wget
    ripgrep
    jq
    shfmt
    strace
    picocom
    scrcpy
    openssh
    sshfs
    nmap
    tcpdump
    ethtool
    usbutils
    pciutils
    vulkan-tools
  ];
}
