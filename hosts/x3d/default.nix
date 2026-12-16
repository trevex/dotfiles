{ pkgs, config, lib, inputs, ... }:
{
  imports = [
    inputs.disko.nixosModules.disko
    ./disk-config.nix
    ./hardware-configuration.nix
  ];


  # nvidia
  hardware.enableAllFirmware = true;
  hardware.enableRedistributableFirmware = lib.mkDefault true;
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    open = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };

  # realtek driver
  boot.kernelPackages = pkgs.linuxPackages_6_12;

  # Disable USB autosuspend: desktop has no battery to save, and autosuspend
  # puts idle input devices (e.g. NuPhy Air75 V2) to sleep after ~2s, dropping
  # the first keystroke on wakeup.
  boot.kernelParams = [ "usbcore.autosuspend=-1" ];

  # windows dual-boot
  time.hardwareClockInLocalTime = true;
  boot.loader.efi.canTouchEfiVariables = true;

  environment.systemPackages = [
    # For debugging and troubleshooting Secure Boot.
    pkgs.sbctl
  ];

  # Lanzaboote currently replaces the systemd-boot module.
  # This setting is usually set to true in configuration.nix
  # generated at installation time. So we force it to false
  # for now.
  boot.loader.systemd-boot.enable = lib.mkForce false;

  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
  };

  users.users.nik.hashedPassword = "$y$j9T$D2b0WHUb1BkJr7wIpX7LH0$vrTmyfrLdD4ct2Wr1QJnSUabaiEC3txQRzISRGmbe74";

  # Enable and configure relevant nixos modules
  my = {
    username = "nik";
    hardware = {
      audio.enable = true;
      bluetooth.enable = true;
      opengl.enable = true;
      printing.enable = false;
    };
    desktop = {
      gnome.enable = true;
      browser = {
        chromium.enable = true;
        firefox.enable = true;
      };
    };
    shell = {
      gnupg.enable = true;
      zsh.enable = true;
    };
    services = {
      docker.enable = true;
      libvirtd.enable = true;
    };
  };

  # Let's also setup and enable some home-manager modules
  my.home = { ... }: {
    home.packages = with pkgs; [
      xclip
      claude-code # via overlay
    ];

    my = {
      term = {
        alacritty = {
          enable = true;
          fontSize = 11.0;
        };
      };
      editors = {
        neovim.enable = true;
      };
      shell = {
        git = {
          enable = true;
          userName = "Niklas Voss";
          userEmail = "niklas.voss@gmail.com";
        };
        direnv.enable = true;
        zsh.enable = true;
      };
    };
  };

  time.timeZone = "Europe/Amsterdam";
}
