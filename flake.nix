{
  description = "Homelab";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    sops-nix.url = "github:Mic92/sops-nix";
    impermanence.url = "github:nix-community/impermanence";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    tangled = {
      url = "git+https://tangled.org/did:plc:j5hmlfdrwkvtxm7cjmu7j2is?ref=refs/tags/v1.20.2&shallow=1";
      flake = false;
    };
    comin = {
      url = "github:nlewo/comin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-utils.url = "github:numtide/flake-utils";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flox = {
      url = "github:flox/flox";
    };
    nix-ai-tools = {
      url = "github:numtide/llm-agents.nix";
    };
    eufy-security = {
      url = "github:fuatakgun/eufy_security";
      flake = false;
    };
    eufy-security-ws = {
      url = "github:bropat/eufy-security-ws";
      flake = false;
    };
  };

  outputs =
    {
      nixpkgs,
      flake-utils,
      home-manager,
      ...
    }@inputs:
    let
      home = import ./nix/home-manager.nix inputs;
      nixos = import ./nix/nixos.nix { inherit inputs home; };
      darwin = import ./nix/darwin.nix { inherit inputs home; };
    in
    {
      darwinConfigurations = darwin.configurations;
      nixosConfigurations = nixos.configurations;
      homeConfigurations = home.standalone;
      checks = import ./nix/checks.nix { inherit nixpkgs nixos darwin; };
    }
    // flake-utils.lib.eachSystem [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ] (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in
      rec {
        packages.default = home-manager.packages.${system}.default;

        devShells.default = import ./nix/shell.nix { inherit pkgs; };
      }
    );
}
