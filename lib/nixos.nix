{ inputs, lib, mylib, pkgs, ... }:

with lib;
with mylib;
let
  sys = "x86_64-linux";
  defaults = {
    imports =
      [
        inputs.home-manager.nixosModules.home-manager
        inputs.nix-flatpak.nixosModules.nix-flatpak
      ]
      # All my personal modules
      ++ (mapModulesRec' (toString ../modules/nixos) import);

    # Configure nix and nixpkgs
    environment.variables.NIXPKGS_ALLOW_UNFREE = "1";
    nix =
      let
        filteredInputs = filterAttrs (n: _: n != "self") inputs;
        nixPathInputs = mapAttrsToList (n: v: "${n}=${v}") filteredInputs;
        registryInputs = mapAttrs (_: v: { flake = v; }) filteredInputs;
      in
      {
        package = pkgs.nixVersions.stable;
        extraOptions = "experimental-features = nix-command flakes impure-derivations ca-derivations";
        nixPath = nixPathInputs ++ [
          "nixpkgs-overlays=${builtins.toString ../overlays}"
          "dotfiles=${builtins.toString ../.}"
        ];
        registry = registryInputs // { dotfiles.flake = inputs.self; };
        settings = {
          sandbox = "relaxed";
          allowed-users = [ "@wheel" ];
          trusted-users = [ "root" "@wheel" ];
          auto-optimise-store = true;
        };
        gc = {
          automatic = true;
          dates = "weekly";
          options = "--delete-older-than 30d";
        };
      };
    system.configurationRevision = with inputs; mkIf (self ? rev) self.rev;
    system.stateVersion = "25.11";

    ## Some reasonable, global defaults
    # This is here to appease 'nix flake check' for generic hosts with no
    # hardware-configuration.nix or fileSystem config.
    # fileSystems."/".device = mkDefault "/dev/disk/by-label/nixos";

    # The global useDHCP flag is deprecated, therefore explicitly set to false
    # here. Per-interface useDHCP will be mandatory in the future, so we enforce
    # this default behavior here.
    networking.useDHCP = mkDefault false;
    # We use network-manager by default
    networking.networkmanager.enable = mkDefault true;

    # Keep the journal from growing without bound
    services.journald.settings.Journal.SystemMaxUse = "1G";

    # Use the latest kernel
    boot = {
      kernelPackages = mkDefault pkgs.linuxPackages_latest;
      loader = {
        efi.canTouchEfiVariables = mkDefault true;
        systemd-boot.configurationLimit = mkDefault 10;
        grub.configurationLimit = mkDefault 10;
      };
    };

    # Just the bear necessities...
    environment.systemPackages = with pkgs; [
      bind
      cached-nix-shell
      git
      vim
      wget
      gnumake
      unzip
    ];


    # On every laptop we want to suspend once the lid is closed
    services.logind.settings.Login.HandleLidSwitch = "suspend";

    # We also want to load the relevant home profile and setup home-manager
    home-manager.extraSpecialArgs = {
      inherit mylib inputs;
    };
    home-manager.sharedModules = (mapModulesRec' (toString ../modules/home) import);
    my.home = { ... }: {
      nixpkgs.config = pkgs.config;
      nixpkgs.overlays = pkgs.overlays;
      my.nixGL.enable = false; # we are on NixOS and should not need nixGL
    };
  };
in
{
  mkHost = path: attrs @ { system ? sys, ... }:
    nixosSystem {
      inherit system;
      specialArgs = { inherit lib inputs system mylib; basePkgs = pkgs; };
      modules = [
        inputs.lanzaboote.nixosModules.lanzaboote
        {
          nixpkgs.pkgs = pkgs;
          networking.hostName = mkDefault (removeSuffix ".nix" (baseNameOf path));
        }
        (filterAttrs (n: v: !elem n [ "system" ]) attrs)
        defaults
        (import path)
      ];
    };

  mapHosts = dir: attrs @ { system ? system, ... }:
    mapModules dir
      (hostPath: mkHost hostPath attrs);
}
