# Determinate is the only Nix installation manager on Darwin. Its upstream
# module is wired in nix/darwin.nix.
{ inputs, ... }:
{
  determinateNix.enable = true;

  ids.gids.nixbld = 30000;
  determinateNix.customSettings = {
    trusted-users = [
      "root"
      "sciyoshi"
    ];
    extra-substituters = [
      "https://cache.flox.dev"
      "https://cache.numtide.com"
      "https://nix-community.cachix.org"
    ];
    extra-trusted-public-keys = [
      "floxhub-1:0QOAlcobcEvq1mqEf4qAYCaWnTTOXpyoRv/PmqfSixM="
      "flox-cache-public-1:7F4OyH7ZCnFhcze3fJdfyXYLQw/aV7GEed86nQ7IsOs="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

  nix.nixPath = [ "nixpkgs=${inputs.nixpkgs}" ];
  nix.registry.nixpkgs.flake = inputs.nixpkgs;
  # nix.linux-builder.enable = true;
  # nix.linux-builder.systems = [ "aarch64-linux" ];
}
