# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).
#laptop
{ config, pkgs, lib, nixpkgs, ... }:

let
  safeHardening = {
    # Memory protections (usually safe)
    MemoryDenyWriteExecute = true;
    LockPersonality = true;
    
    # Namespace isolation (usually safe)
    RestrictNamespaces = true;
    #PrivateTmp = true;
    
    # Basic protections
    ProtectClock = true;
    ProtectHostname = true;
    ProtectControlGroups = true;
    
    # Device restrictions (usually safe)
    PrivateDevices = true;
    ProtectProc = "invisible";
    ProcSubset = "pid";
    
    # SUID restrictions (usually safe)
    RestrictSUIDSGID = true;
    
    # Realtime restrictions (usually safe unless audio/video)
    RestrictRealtime = true;
  };

  nurpkgs = import (builtins.fetchTarball {
    url = "https://github.com/nix-community/NUR/archive/main.tar.gz";
    sha256 = "0000000000000000000000000000000000000000000000000000";
  }) { inherit pkgs; };
  unstable = import (fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/tarball/nixos-unstable";
    sha256 = "sha256-SvB8u5qaJAOwZZyZciqTVOg/rBoUs2w0sFTU6ED51AQ=";
  }) {
    config.allowUnfree = true;
    system = "x86_64-linux";
  };
  original_services = config.systemd.services; # because of recursion in nix it needs to be copied
  hardened = lib.mkMerge [
    (lib.mapAttrs (name: service: {
      serviceConfig = lib.mapAttrs (k: v: lib.mkOptionDefault v) safeHardening;
    }) config.systemd.services)
  ];

in{
    #systemd.services =  {
    #  "*" = {
    #    serviceConfig = lib.mapAttrs (k: v: lib.mkOptionDefault v) safeHardening;
    #  };
    #};
    #systemd.services.bluetooth.serviceConfig = {};

  _module.args = {inherit unstable;};
  nix.settings.experimental-features = ["nix-command" "flakes"];
  nix.settings.auto-optimise-store = true;

  nix.package = pkgs.lixPackageSets.latest.lix;
  #nix.settings.allowUnfree = true;

  #nixpkgs.overlays = [nurpkgs.overlay];

  nixpkgs.overlays = [
    (self: super: {
      unstable = import unstable.path {
        inherit (super) system config;
      };
    })

    (final: prev: { #lix
      inherit (prev.lixPackageSets.stable)
      nixpkgs-review
      nix-eval-jobs
      nix-fast-build
      colmena;
    })
  ];

  nixpkgs.config.packageOverrides = pkgs: {
    nur = import (builtins.fetchTarball "https://github.com/nix-community/NUR/archive/main.tar.gz") {
      inherit pkgs;
    };
  };
  #nixpkgs.config.permittedInsecurePackages = [
  #  "electron-39.8.10"
  #  "ventoy-1.1.10"
  #];

  imports = 
    [
      #(import "${home-manager}/nixos")
      #inputs.net-merge.nixosModules.default
      ./hardware-configuration.nix
      ./packages.nix
      ../modules/common.nix
    ];
  users.users.istipisti113 = {
    isNormalUser = true;
    extraGroups = [ "video" "wheel" "input" 
      #"uinput"
      "networkmanager" "bluetooth" "adbusers" "plugdev" "dialout"];
    shell = pkgs.fish;
  };
  #home-manager.backupFileExtension = "backup";

  #home-manager.users.istipisti113 = import /home/istipisti113/.config/home-manager/home.nix;
  #nixpkgs.config.allowUnfree = true;
  #nixpkgs.config.nvidia.acceptLicense = true;

  boot.kernel.sysctl = {
    "kernel.kptr_restrict" = 2;
    "net.ipv4.tcp_syncookies" = 1;
  };
  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  #boot.resumeDevice = "/dev/disk/by-uuid/fcf14eaf-ee88-4a23-838a-5b23386b8187";
  boot.initrd.luks.devices."luks-7ae0038e-0f2c-4655-8a6b-0ca7766005a6".device = "/dev/disk/by-uuid/7ae0038e-0f2c-4655-8a6b-0ca7766005a6";

  #boot.kernelPackages = pkgs.linuxPackages; # LTS
  boot.kernelPackages = pkgs.linuxPackages_zen; # zen
  #boot.kernelPackages = pkgs.linuxPackages_latest; # Latest
  boot.extraModulePackages =  [
    #pkgs.linuxPackages_latest.v4l2loopback # was working on 7.3.3, not on zen
    config.boot.kernelPackages.v4l2loopback
  ];
  boot.kernelModules = ["v4l2loopback" 
    #"uinput" 
    "hid-sony" "hid-playstation"];
  boot.kernelParams = ["modpbrobe.blacklist=dvb_usb_rtl28xxu"];
  boot.extraModprobeConfig = ''
    options v4l2loopback devices=1 video_nr=10 exclusive_caps=1 card_label="xiaomi FullHD Webcam"
    options hid_sony oem_hotplug=1
  '';
  #boot.supportedFilesystems = ["nfs"];

    #security.audit = {
    #  enable = true;
    #  #rules = [ "-a exit,always -F arch=b64 -S execve" ];
    #};

  security.wrappers = {
    bwrap = {
      owner = "root";
      group = "root";
      source = "${pkgs.bubblewrap}/bin/bwrap";
      setuid = false;
    };
  };
  security.polkit.enable = true;
  #swapDevices = lib.mkForce [{device = "/dev/disk/by-uuid/fcf14eaf-ee88-4a23-838a-5b23386b8187";}];


  networking.hostName = "nixos_laptop"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;
  networking.firewall = {
    rejectPackets = true;
  };

  networking.nameservers = [ "1.1.1.1" "8.8.8.8" ];

  # Set your time zone.
  time.timeZone = "Europe/Budapest";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "hu_HU.UTF-8";
    LC_IDENTIFICATION = "hu_HU.UTF-8";
    LC_MEASUREMENT = "hu_HU.UTF-8";
    LC_MONETARY = "hu_HU.UTF-8";
    LC_NAME = "hu_HU.UTF-8";
    LC_NUMERIC = "hu_HU.UTF-8";
    LC_PAPER = "hu_HU.UTF-8";
    LC_TELEPHONE = "hu_HU.UTF-8";
    LC_TIME = "hu_HU.UTF-8";
  };

  #xdg.portal = {
  #  enable = true;
  #  xdgOpenUsePortal = true;
  #  extraPortals = [pkgs.xdg-desktop-portal-gtk];
  #  config.common = {
  #    default = ["gtk"];
  #  };
  #};

  #services.input-remapper.enable = true;
  #hardware.steam-hardware.enable = true;

  #services.udev.extraRules = ''
  ## DualShock 4 (Gen 1 & 2) over Bluetooth
  #KERNEL=="hidraw*", ATTRS{idVendor}=="054c", ATTRS{idProduct}=="05c4", MODE="0666"
  #KERNEL=="hidraw*", ATTRS{idVendor}=="054c", ATTRS{idProduct}=="09cc", MODE="0666"

  ## Ensure it is treated as a gamepad, not a mouse
  #ENV{ID_INPUT_JOYSTICK}="1"
  #ENV{ID_INPUT_MOUSE}="0"
  #'';

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  #networking.wireguard.enable = true;
  #services.resolved.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  security.sudo.enable = true;
  #security.apparmor.enable = true;

  # Allow unfree packages
  #nixpkgs.config.allowUnfree = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  #environment.sessionVariables = { DOTNET_ROOT = "${pkgs.dotnet-sdk}/share/dotnet"; };

  hardware.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
    wireplumber.enable = true;
    extraConfig.pipewire."10-clock-rate" = {
      "context.properties" = {
        "default.clock.allowed-rates" = [ 48000 ];
      };
    };
  };

  fonts.packages = [
    pkgs.nerd-fonts.jetbrains-mono
  ];
  services.teamviewer.enable = true;

  #services.logmein-hamachi.enable = true;
  #services.tailscale.enable = true;
  #services.tailscale.package = unstable.tailscale;
  #services.mullvad-vpn.enable = true;

  #services.flatpak.enable = true;

  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    xorg.libX11
    libGL
    libxml2
    zlib
    stdenv.cc.cc.lib
  ];

  programs.localsend = {
    enable = true;
    openFirewall = true;
  };

  programs.steam = {
    enable = true;
    #remotePlay.openFirewall = true; # Open ports in the firewall for Steam Remote Play
    #dedicatedServer.openFirewall = true; # Open ports in the firewall for Source Dedicated Server
    #localNetworkGameTransfers.openFirewall = true; # Open ports in the firewall for Steam Local Network Game Transfers
  };
  programs.gamescope.enable = true;
  programs.gamemode.enable = true;

  services.xserver.desktopManager.plasma6.enable = true;
  services.xserver.displayManager.sddm.enable = false;
  services.xserver.enable = true;

  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  programs.hyprland.enable = false;
  programs.zsh.enable = true;
  programs.fish.enable = true;
  programs.sway = {
    enable = true;
    xwayland.enable = true;
    wrapperFeatures.gtk = true;
    extraSessionCommands = ''
      export __NV_PRIME_RENDER_OFFLOAD=1
      export __VK_LAYER_NV_optimus=NVIDIA_only
      export WLR_RENDERER=vulkan
    '';
    # export __NV_PRIME_RENDER_OFFLOAD_PROVIDER=NVIDIA-G0
    #  export __GLX_VENDOR_LIBRARY_NAME=nvidia
  };

  hardware.rtl-sdr.enable = false;
  services.udev.packages = with pkgs; [via oversteer rtl-sdr game-devices-udev-rules];
  hardware.enableRedistributableFirmware = true;
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
      #settings = {
      #  General = {
      #    Enable = "Source,Sink,Media,Socket";
      #    UserspaceHID = true;
      #  }; 
      #};
  };

  hardware.keyboard.qmk.enable = true;
  hardware.graphics.enable = true;
  hardware.graphics.enable32Bit = true;

  hardware.nvidia = {
    modesetting.enable = lib.mkDefault true;
    #package = config.boot.kernelPackages.nvidiaPackages.latest;
    package = config.boot.kernelPackages.nvidiaPackages.mkDriver {
      version = "595.91.07";
      sha256_64bit = "sha256-yiPIjdJLB6GRZE4eEc+3vN11NzBXSa9A+YABiwleYxM=";
      sha256_aarch64 = "sha256-fqkN7ONFXtTeXyu2mQxorrk362Epxq3bz88hhKYQzwQ=";
      openSha256 = "sha256-OB8Epd+qn/WywxsPiFpxEOAzlJqb6I1SyRoV3a8l71k=";
      settingsSha256 = "sha256-QzT8Cw1luuZGP9DUje3HN/0ngiayqHURj+bqPsxlJ5w=";
      persistencedSha256 = "sha256-3JQBaNmkwxvCXv9q8aHKas6VZM/JjLsuilC2t7ET0u0=";
    };
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    open = false;
    nvidiaSettings = true;
    prime = {
      sync.enable = false;
      intelBusId = "PCI:0:2:0";
      nvidiaBusId = "PCI:1:0:0";
         offload = {
           enable = true;
           enableOffloadCmd = true;
         };
    };
  };
    #hardware.nvidia = {
    #  open = false;
    #};
  services.xserver.videoDrivers = [ "modesetting" "nouveau"];
  #services.xserver.videoDrivers = [ "modesetting" "nouveau" "nvidia" ];
  #services.xserver.videoDrivers = [ "nvidia" ]; 
  services.blueman.enable = true;

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  #services.openssh.enable = true;

  # Open ports in the firewall.
  networking.firewall.allowedTCPPorts = [  ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.11"; # Did you read the comment?

  #programs.adb.enable = true;
  nixpkgs.config.allowUnfree = lib.mkOverride 0 true;
  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [
    "cmp-nvim-lsp-document-symbol"
  ];
  #nixpkgs.config.nvidia.acceptLicense = lib.mkOverride 0 true;

  specialisation = {
    #on-the-go.configuration = {
    #  system.nixos.tags = [ "on-the-go" ];
    #  hardware.nvidia = {
    #    prime.offload.enable = lib.mkForce true;
    #    prime.offload.enableOffloadCmd = lib.mkForce true;
    #    prime.sync.enable = lib.mkForce false;
    #  };
    #};
    #net-merge.configuration = {
    #  programs.net-merge = {
    #    enable = true;
    #    autostart = true;
    #  };
    #  networking.networkmanager.enable = true;
    #  networking.firewall = {
    #    #rejectPackets = true;
    #    checkReversePath = false; #net-merge
    #    trustedInterfaces = [ "net-merge" ];
    #  };
    #};

    nvidia-offload.configuration = {
      #nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (nixpkgs.lib.getName pkg) [
      #  "nvidia-x11"
      #  "nvidia-settings"
      #  "nvidia-persistenced"
      #];
      #boot.blacklistedKernelModules = [ "i915" ];
      nixpkgs.config.allowUnfree = lib.mkOverride 0 true;
      boot.kernelPackages = lib.mkForce pkgs.linuxPackages; # LTS
      #boot.kernelPackages = lib.mkForce pkgs.linuxPackages_zen; # zen
      #nixpkgs.config.nvidia.acceptLicense = lib.mkOverride 0 true;
      #nixpkgs.config.allowUnfreePredicate = _: true;
      hardware.nvidia = {
        #package = config.boot.kernelPackages.nvidiaPackages.latest;
        #package = config.boot.kernelPackages.nvidiaPackages.mkDriver {
        #  version = "595.91.07";
        #  sha256_64bit = "sha256-yiPIjdJLB6GRZE4eEc+3vN11NzBXSa9A+YABiwleYxM=";
        #  sha256_aarch64 = "sha256-fqkN7ONFXtTeXyu2mQxorrk362Epxq3bz88hhKYQzwQ=";
        #  openSha256 = "sha256-OB8Epd+qn/WywxsPiFpxEOAzlJqb6I1SyRoV3a8l71k=";
        #  settingsSha256 = "sha256-QzT8Cw1luuZGP9DUje3HN/0ngiayqHURj+bqPsxlJ5w=";
        #  persistencedSha256 = "sha256-3JQBaNmkwxvCXv9q8aHKas6VZM/JjLsuilC2t7ET0u0=";
        #};
        modesetting.enable =  true;
        nvidiaSettings = true;
        open = lib.mkForce false;
        prime = {
          sync.enable = false;
          intelBusId = "PCI:0:2:0";
          nvidiaBusId = "PCI:1:0:0";
          offload = {
            enable = lib.mkForce true; 
            enableOffloadCmd = lib.mkForce true;
          };
        };
      };
      services.xserver.videoDrivers = lib.mkForce [  "nvidia" ]; 
    };
  };
}
