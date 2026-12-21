{ inputs, home }:
let
  mkHost =
    {
      system,
      host,
      extraModules ? [ ],
    }:
    inputs.darwin.lib.darwinSystem {
      inherit system;
      specialArgs = { inherit inputs; };
      modules = [
        inputs.determinate.darwinModules.default
        home.darwinModule
      ]
      ++ extraModules
      ++ [ host ];
    };
in
{
  fellow-sci = mkHost {
    system = "aarch64-darwin";
    host = ../hosts/fellow-sci;
    extraModules = [ inputs.comin.darwinModules.comin ];
  };
}
