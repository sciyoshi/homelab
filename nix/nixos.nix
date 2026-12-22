{ inputs, home }:
let
  mkHost =
    {
      system,
      host,
      extraModules ? [ ],
      extraSpecialArgs ? { },
    }:
    inputs.nixpkgs.lib.nixosSystem {
      specialArgs = {
        inherit inputs;
      }
      // extraSpecialArgs;
      modules = [
        (
          { pkgs, ... }:
          {
            nixpkgs.hostPlatform = system;
            nix.package = pkgs.nixVersions.latest;
          }
        )
        home.nixosModule
        inputs.sops-nix.nixosModules.sops
        inputs.impermanence.nixosModules.impermanence
      ]
      ++ extraModules
      ++ [ host ];
    };
in
{
  inherit mkHost;

  configurations.koi = mkHost {
    system = "x86_64-linux";
    host = ../hosts/koi;
    extraModules = [ inputs.disko.nixosModules.disko ];
  };

  configurations.scilo = mkHost {
    system = "x86_64-linux";
    host = ../hosts/scilo;
  };

  configurations.sci = mkHost {
    system = "x86_64-linux";
    host = ../hosts/sci;
  };

  configurations.misaki = mkHost {
    system = "aarch64-linux";
    host = ../hosts/misaki.nix;
    # sd-utils/sd.nix imports the Btrfs image builder from nixpkgs.
    extraSpecialArgs = { inherit (inputs) nixpkgs; };
    extraModules = [
      ./sd-utils/sd-aarch64.nix
      inputs.nixos-hardware.nixosModules.raspberry-pi-4
    ];
  };
}
