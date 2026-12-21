{
  nixpkgs,
  home-manager,
  sops-nix,
  impermanence,
  disko,
  nixos-hardware,
  ...
}@inputs:
let
  makeSystem =
    hostModules:
    nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        home-manager.nixosModules.home-manager
        sops-nix.nixosModules.sops
        impermanence.nixosModules.impermanence
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit inputs; };
          home-manager.users.sciyoshi = import ../home;
        }
      ]
      ++ hostModules;
    };
in
{
  "koi" = makeSystem [
    disko.nixosModules.disko
    ../hosts/koi
  ];
  "scilo" = makeSystem [ ../hosts/scilo ];
  "sci" = makeSystem [ ../hosts/sci ];

  "misaki" = nixpkgs.lib.nixosSystem {
    specialArgs = {
      inherit nixpkgs;
    };
    modules = [
      ./sd-utils/sd-aarch64.nix
      nixos-hardware.nixosModules.raspberry-pi-4
      home-manager.nixosModules.home-manager
      sops-nix.nixosModules.sops
      impermanence.nixosModules.impermanence
      {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.extraSpecialArgs = { inherit inputs; };
        home-manager.users.sciyoshi = import ../home;
      }
      ../hosts/misaki.nix
    ];
  };
}
