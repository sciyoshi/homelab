{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  account = "${config.homelab.homeAssistant.credentialsDirectory}/eufy-security.json";
in
{
  nixpkgs.overlays = [
    (import ../../../overlays/eufy-security.nix inputs)
  ];

  services.home-assistant.customComponents = [ pkgs.home-assistant-custom-components.eufy_security ];

  # Eufy's P2P video is fed into go2rtc by the custom integration.
  services.go2rtc = {
    enable = true;
    settings = {
      api.listen = "127.0.0.1:1984";
      rtsp.listen = "127.0.0.1:8554";
      webrtc.listen = "";
      # Bound FFmpeg's startup probing for the Eufy live-video pipeline.
      ffmpeg.eufy = "-fflags nobuffer -flags low_delay -analyzeduration 1000000 -probesize 65536 -timeout {timeout} -user_agent go2rtc/ffmpeg -rtsp_transport tcp -i {input}";
    };
  };

  # go2rtc's stream-registration API writes to its first config file. Keep these
  # transient entries writable while loading declarative settings from the store.
  systemd.services.go2rtc = {
    serviceConfig = {
      RuntimeDirectory = "go2rtc";
      RuntimeDirectoryMode = "0700";
      ExecStart = lib.mkForce (
        "${pkgs.go2rtc}/bin/go2rtc -config /run/go2rtc/streams.yaml -config "
        + (pkgs.formats.yaml { }).generate "go2rtc.yaml" config.services.go2rtc.settings
      );
    };
    preStart = ''
      : > /run/go2rtc/streams.yaml
    '';
  };

  users.groups.eufy-security = { };
  users.users.eufy-security = {
    isSystemUser = true;
    group = "eufy-security";
  };

  systemd.services.eufy-security = {
    description = "Eufy Security WebSocket bridge";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    # Provision the root-only account file before first start (docs/home-assistant.md).
    # Restart after edits so systemd refreshes the private credential copy.
    unitConfig.ConditionPathExists = account;
    serviceConfig = {
      User = "eufy-security";
      Group = "eufy-security";
      StateDirectory = "eufy-security";
      StateDirectoryMode = "0700";
      RuntimeDirectory = "eufy-security";
      RuntimeDirectoryMode = "0700";
      WorkingDirectory = "/var/lib/eufy-security";
      LoadCredential = "account.json:${account}";
      UMask = "0077";
      Restart = "on-failure";
      RestartSec = 10;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      RestrictSUIDSGID = true;
    };
    script = ''
      ${pkgs.jq}/bin/jq '. + {
        persistentDir: "/var/lib/eufy-security",
        trustedDeviceName: "Home Assistant ${config.networking.hostName}"
      }' "$CREDENTIALS_DIRECTORY/account.json" > "$RUNTIME_DIRECTORY/config.json"
      exec ${pkgs.eufy-security-ws}/bin/eufy-security-server \
        --host 127.0.0.1 --port 3000 --config "$RUNTIME_DIRECTORY/config.json"
    '';
  };

  environment.persistence = lib.mkIf (config.fileSystems ? "/persist") {
    "/persist".directories = [
      {
        directory = "/var/lib/eufy-security";
        user = "eufy-security";
        group = "eufy-security";
        mode = "0700";
      }
    ];
  };
}
