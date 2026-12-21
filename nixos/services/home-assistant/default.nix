{ config, lib, ... }:
{
  imports = [
    ./automations.nix
    ./thread-matter.nix
    ./google.nix
    ./eufy.nix
    ./funnel.nix
  ];

  options.homelab.homeAssistant.credentialsDirectory = lib.mkOption {
    type = lib.types.addCheck lib.types.externalPath builtins.isString;
    description = "Root-only directory holding the Google and Eufy credentials.";
  };

  config = {
    nixpkgs.overlays = [
      (import ../../../overlays/home-assistant-yalexs.nix)
    ];

    services.home-assistant = {
      enable = true;
      # Add integrations configured through the UI here so Nix installs their dependencies.
      extraComponents = [
        "august"
        "casper_glow" # Casper Glow light, advertised over Bluetooth as Jar_0.
        "default_config"
        "esphome"
        "ffmpeg"
        "matter"
        "met"
        "otbr"
        "stream"
        "thread"
        "zha" # ConBee II; the NixOS module also grants serial-device access.
      ];
      config = {
        default_config = { };
        homeassistant = {
          name = "Home";
          unit_system = "metric";
          time_zone = config.time.timeZone;
        };
      };
    };

    networking.firewall.allowedTCPPorts = [ 8123 ];

    environment.persistence = lib.mkIf (config.fileSystems ? "/persist") {
      "/persist".directories = [
        {
          directory = config.services.home-assistant.configDir;
          user = "hass";
          group = "hass";
          mode = "0700";
        }
      ];
    };
  };
}
