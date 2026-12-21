inputs@{ darwin, home-manager, ... }:
{
  "fellow-sci" = darwin.lib.darwinSystem {
    system = "aarch64-darwin";
    modules = [
      inputs.determinate.darwinModules.default
      inputs.comin.darwinModules.comin
      ../hosts/fellow-sci
      home-manager.darwinModules.home-manager
    ];
    specialArgs = { inherit inputs; };
  };
}
