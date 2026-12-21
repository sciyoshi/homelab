{ config, ... }:
{
  nixpkgs.overlays = [
    (import ../../../overlays/home-assistant-google.nix)
  ];

  services.home-assistant.config.google_assistant = {
    project_id = "saint-hubert-0dba4";
    service_account = "!include /run/credentials/home-assistant.service/google-home.json";
    report_state = true;
    # Expose every entity supported by the Google Assistant integration.
    expose_by_default = true;
    # HA's default domain list omits cameras, buttons, and input buttons.
    exposed_domains = [
      "alarm_control_panel"
      "binary_sensor"
      "button"
      "camera"
      "climate"
      "cover"
      "event"
      "fan"
      "group"
      "humidifier"
      "input_boolean"
      "input_button"
      "input_select"
      "lawn_mower"
      "light"
      "lock"
      "media_player"
      "scene"
      "script"
      "select"
      "sensor"
      "switch"
      "vacuum"
      "valve"
      "water_heater"
    ];
  };

  # Install the service-account JSON before switching; see README.md.
  systemd.services.home-assistant.serviceConfig.LoadCredential = [
    "google-home.json:${config.homelab.homeAssistant.credentialsDirectory}/google-home.json"
  ];
}
