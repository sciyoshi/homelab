# Optional development environment: container and VM tooling, language
# runtimes and DNS for the local development zones.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.homelab.development;
  # The same development zone is used on Linux.
  domain = "sci.fellow.dev";
  agentsDomain = "sci-agents.fellow.dev";
in
{
  options.homelab.development.colimaAddress = lib.mkOption {
    type = lib.types.str;
    example = "192.168.64.3";
    description = "Address of the Colima VM that serves ${agentsDomain}.";
  };

  config = {
    nixpkgs.config.permittedInsecurePackages = [
      "nodejs-16.20.0"
    ];

    # nixpkgs.overlays = [
    #   (import ../../overlays/mysql80.nix)
    # ];

    environment.systemPackages = [
      pkgs.python313
      # Lima manages standalone VMs; Colima manages the container VM.
      # docker-client includes Compose and Buildx.
      pkgs.lima
      pkgs.colima
      pkgs.docker-client
      pkgs.docker-credential-helpers
      pkgs.podman
      pkgs.podman-compose
      inputs.flox.packages.${pkgs.stdenv.hostPlatform.system}.default
      # pkgs.mysql80
      pkgs.apacheKafka
      pkgs.python311Packages.supervisor
      pkgs.bun
      pkgs.just
      pkgs.process-compose
    ];

    services.dnsmasq.enable = true;
    environment.etc."dnsmasq.conf".text = ''
      listen-address=127.0.0.1
      port=53
      address=/${domain}/127.0.0.1
      address=/${domain}/::1
      # Colima openshell's shared VM address; HTTPS is served by Traefik.
      local=/${agentsDomain}/
      address=/${agentsDomain}/${cfg.colimaAddress}
    '';
    environment.etc."resolver/${agentsDomain}".text = ''
      nameserver 127.0.0.1
    '';
  };
}
