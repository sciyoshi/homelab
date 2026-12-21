{ nixpkgs, home-manager, ... }@inputs:
let
  extraSpecialArgs = { inherit inputs; };
  commonHome = ../home;
  embedded.home-manager = {
    useGlobalPkgs = true;
    inherit extraSpecialArgs;
  };
in
{
  nixosModule = {
    imports = [
      home-manager.nixosModules.home-manager
      embedded
    ];
    home-manager.useUserPackages = true;
    # Wrapping this in another imports list changes the activation package.
    home-manager.users.sciyoshi = import commonHome;
  };

  darwinModule = {
    imports = [
      home-manager.darwinModules.home-manager
      embedded
    ];
    home-manager.users.sciyoshi.imports = [ commonHome ];
  };

  standalone.sciyoshi = home-manager.lib.homeManagerConfiguration {
    pkgs = import nixpkgs {
      system = "x86_64-linux";
      config.allowUnfree = true;
    };
    inherit extraSpecialArgs;
    modules = [
      commonHome
      ../home/standalone.nix
    ];
  };
}
