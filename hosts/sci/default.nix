# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    # Include the results of the hardware scan.
    ./hardware.nix
    ../../nixos/nix-cache.nix
  ];

  home-manager.users.sciyoshi.imports = [
    ../../home/sci.nix
  ];

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # Put new user profiles and channel expressions in $XDG_STATE_HOME/nix
  # (profile and defexpr), instead of ~/.nix-profile and ~/.nix-defexpr.
  # Home Manager follows this setting too. No old profile/channel is imported;
  # the unused legacy link/directory can be removed after switching.
  nix.settings.use-xdg-base-directories = true;

  # Root resets at boot, so sudo cannot remember having shown its lecture.
  security.sudo.extraConfig = ''
    Defaults lecture = never
  '';

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 3;

  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [
      "/"
      "/srv/data"
    ];
  };

  # Impermanence behavior and recovery notes are in README.md.
  boot.initrd.systemd.services.rollback = {
    description = "Restore the empty Btrfs root";
    unitConfig = {
      DefaultDependencies = false;
      ConditionKernelCommandLine = "!impermanence.disable=1";
    };
    after = [
      "local-fs-pre.target"
      "initrd-root-device.target"
    ];
    before = [ "sysroot.mount" ];
    requiredBy = [ "sysroot.mount" ];
    path = [
      pkgs.btrfs-progs
      pkgs.coreutils
      pkgs.util-linux
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      set -euo pipefail
      top=/btrfs-tmp
      mkdir -p "$top"
      mount -t btrfs -o subvolid=5 ${config.fileSystems."/".device} "$top"
      trap 'umount "$top"' EXIT

      # Validate both targets before deleting anything. Never follow symlinks.
      test ! -L "$top/blank"
      btrfs subvolume show "$top/blank" >/dev/null
      test "$(btrfs property get -ts "$top/blank" ro)" = "ro=true"
      # A missing password hash must not destroy the installed root.
      test -s "$top/persist/passwords/sciyoshi"

      test ! -L "$top/root"
      if [ -e "$top/root" ]; then
        btrfs subvolume show "$top/root" >/dev/null
        # Native recursion avoids parsing human-readable subvolume paths.
        btrfs subvolume delete --recursive "$top/root"
      fi
      btrfs subvolume snapshot "$top/blank" "$top/root"
    '';
  };

  specialisation.no-rollback.configuration.boot.kernelParams = [
    "impermanence.disable=1"
  ];

  environment.persistence."/persist" = {
    hideMounts = true;
    directories = [
      "/etc/NetworkManager/system-connections"
      "/var/lib/NetworkManager"
      "/var/lib/bluetooth"
      "/var/lib/nixos"
      "/var/lib/tailscale"
      {
        directory = "/var/lib/ha-tailscale";
        mode = "0700";
      }
      "/var/log"
      {
        directory = config.services.home-assistant.configDir;
        user = "hass";
        group = "hass";
        mode = "0700";
      }
      # Thread network keys and Matter fabric credentials must survive rollback.
      {
        directory = "/var/lib/thread";
        mode = "0700";
      }
      {
        directory = "/var/lib/matter-server";
        user = "matter-server";
        group = "matter-server";
        mode = "0700";
      }
      {
        directory = "/var/lib/eufy-security";
        user = "eufy-security";
        group = "eufy-security";
        mode = "0700";
      }
    ];
    files = [
      "/etc/machine-id"
      "/etc/ssh/ssh_host_ed25519_key"
      "/etc/ssh/ssh_host_ed25519_key.pub"
      "/etc/ssh/ssh_host_rsa_key"
      "/etc/ssh/ssh_host_rsa_key.pub"
    ];
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.kernelParams = [ "hid_apple.fnmode=2" ];

  fonts.packages = with pkgs; [
    fira-code
    fira-code-symbols
    noto-fonts
    victor-mono
    nerd-fonts.jetbrains-mono
    nerd-fonts.victor-mono
    nerd-fonts.fira-code
  ];

  boot.supportedFilesystems = [
    "ntfs"
    "btrfs"
  ];

  # programs.xwayland.enable = true;
  # programs.sway.enable = true;
  # services.greetd.enable = true;
  # services.greetd.settings = rec {
  #   initial_session = {
  #     command = "${pkgs.sway}/bin/sway";
  #     user = "sciyoshi";
  #   };
  #   default_session = initial_session;
  # };
  # services.xserver.displayManager.gdm.wayland = true;

  networking.hostName = "sci"; # Define your hostname.
  networking.firewall.checkReversePath = "loose";
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;
  networking.networkmanager.dns = "systemd-resolved";
  networking.networkmanager.wifi.powersave = false;

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  systemd.network.wait-online.enable = false;
  systemd.services."systemd-networkd-wait-online".enable = false;

  services.resolved.enable = true;

  systemd.network.enable = true;

  systemd.network.networks."30-sci-split" = {
    matchConfig.Name = "lo";
    dns = [ "127.0.0.1" ];
    domains = [ "~sci.fellow.dev" ];
    linkConfig.RequiredForOnline = "no";
  };

  services.sshd.enable = true;

  services.dnsmasq = {
    enable = true;
    settings = {
      address = [
        "/sci.fellow.dev/127.0.0.1"
        "/sci.fellow.dev/::1"
      ];
      local = "/sci.fellow.dev/";
      no-resolv = true;
      listen-address = "127.0.0.1,::1";
      bind-interfaces = true;
      txt-record = "sci.fellow.dev,SOA,ns.sci.fellow.dev. hostmaster.sci.fellow.dev. 1 3600 600 86400 60";
      host-record = "ns.sci.fellow.dev,127.0.0.1,::1";
    };
  };

  # Set your time zone.
  time.timeZone = "America/Toronto";
  time.hardwareClockInLocalTime = true;

  # Select internationalisation properties.
  i18n.defaultLocale = "en_CA.UTF-8";

  # Enable the X11 windowing system.
  services.xserver.enable = true;

  # Enable the GNOME Desktop Environment.
  # services.displayManager.gdm.enable = true;
  # services.desktopManager.gnome.enable = true;

  services.greetd = {
    enable = true;
    settings = rec {
      default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd ${config.programs.niri.package}/bin/niri-session";
        user = "greeter";
      };

      initial_session = default_session;
    };
  };

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  # sound.enable = true;
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.xserver.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.sciyoshi = {
    isNormalUser = true;
    description = "Samuel Cormier-Iijima";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
    shell = pkgs.zsh;
    hashedPasswordFile = "/persist/passwords/sciyoshi";
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHza4EH8WS4lwVWhoLBPqAXv8u3rqGibpPRX5KCxoOwE samuel@cormier-iijima.com"
    ];
  };

  programs.zsh.enable = true;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [
    (import ../../overlays/herdr-app.nix inputs.nix-ai-tools)
    (import ../../overlays/chatgpt.nix)
    (import ../../overlays/eufy-security.nix)
    (import ../../overlays/home-assistant-google.nix)
    (import ../../overlays/home-assistant-yalexs.nix)
    (import ../../overlays/matter-server.nix)
  ];

  services.tailscale = {
    enable = true;
    # Allow the desktop tray to switch accounts and manage the connection.
    extraSetFlags = [ "--operator=sciyoshi" ];
  };

  # Keep HA's public endpoint on the personal tailnet when the desktop switches
  # accounts. Only Tailscale's identity is persistent; login once per README.md.
  containers.ha-tailscale = {
    autoStart = true;
    ephemeral = true;
    # Share loopback to reach HA, but create no VPN interface or host routes.
    privateNetwork = false;
    bindMounts."/var/lib/tailscale" = {
      hostPath = "/var/lib/ha-tailscale";
      isReadOnly = false;
    };
    config = {
      nixpkgs.pkgs = pkgs;
      system.stateVersion = "26.05";
      networking = {
        hostName = "ha-sci";
        useHostResolvConf = true;
        firewall.enable = false;
      };
      services.tailscale = {
        enable = true;
        interfaceName = "userspace-networking";
        port = 0; # Do not contend with the desktop daemon's UDP port.
        disableTaildrop = true;
        extraSetFlags = [
          "--hostname=ha-sci"
          "--accept-dns=false"
          "--accept-routes=false"
        ];
      };
      # The upstream stop hook cleans up kernel VPN rules. This instance has
      # none, and must not touch the desktop daemon's rules in the shared netns.
      systemd.services.tailscaled.serviceConfig.ExecStopPost = [ "" ];
      systemd.services.ha-funnel = {
        description = "Home Assistant Tailscale Funnel";
        wantedBy = [ "multi-user.target" ];
        wants = [ "tailscaled.service" ];
        after = [
          "tailscaled.service"
          "tailscaled-set.service"
        ];
        unitConfig.StartLimitIntervalSec = 0;
        serviceConfig = {
          Restart = "always";
          RestartSec = 30;
        };
        path = [
          pkgs.tailscale
          pkgs.jq
        ];
        enableStrictShellChecks = true;
        script = ''
          # Retry until the one-time browser login / device approval is done.
          tailscale status --json --peers=false | jq -e '.BackendState == "Running"' >/dev/null
          # Foreground mode ties public exposure to this service's lifetime.
          exec tailscale funnel --yes --https=443 http://127.0.0.1:8123
        '';
      };
    };
  };

  # ZG-808Z (CC2652P1): Koenkk OpenThread RCP 2025.3.1, dedicated to Thread.
  # The ConBee II remains the ZHA radio. See README.md for firmware and pairing.
  services.openthread-border-router = {
    enable = true;
    backboneInterfaces = [ "enp5s0" ];
    radio = {
      device = "/dev/serial/by-id/usb-1a86_USB_Serial-if00-port0";
      baudRate = 460800;
      flowControl = false;
      # Release the CH340 control lines so the RCP can leave reset/bootloader mode.
      urlQueryString = "uart-init-deassert";
    };
    rest.listenAddress = "127.0.0.1";
    rest.listenPort = 5583;
  };

  services.matter-server = {
    enable = true;
    extraArgs = {
      listen-address = "127.0.0.1";
      primary-interface = "enp5s0";
      bluetooth-adapter = 0;
    };
  };

  # Use a stable owner for the impermanence bind mount instead of DynamicUser's
  # /var/lib/private state directory and transient UID.
  users.groups.matter-server = { };
  users.users.matter-server = {
    isSystemUser = true;
    group = "matter-server";
  };
  systemd.services.matter-server = {
    wants = [ "bluetooth.service" ];
    after = [ "bluetooth.service" ];
    serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = "matter-server";
      Group = "matter-server";
    };
  };

  # Discovery and Matter traffic on the LAN; DNS and Matter from the Thread mesh.
  # OTBR enables IPv6 forwarding. Its REST API and Matter's WebSocket stay local.
  networking.firewall.interfaces = {
    enp5s0.allowedUDPPorts = [
      5353
      5540
    ];
    wpan0.allowedUDPPorts = [
      53
      5353
      5540
    ];
  };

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
    customComponents = [ pkgs.home-assistant-custom-components.eufy_security ];
    config = {
      default_config = { };
      google_assistant = {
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
      # Load automations saved by the UI from the writable state directory.
      automation = "!include automations.yaml";
      "automation managed" = [
        {
          id = "desk_knob_toggle_lamps";
          alias = "Desk Knob: toggle Floor Lamp, Asano Lamp and Glow";
          # Remove the outlet from ZHA's Office Lights group first: direct Zigbee
          # control would race the state snapshot used by this automation.
          triggers =
            map
              (command: {
                trigger = "event";
                event_type = "zha_event";
                event_data = {
                  device_ieee = "8c:65:a3:ff:fe:ba:75:5b";
                  endpoint_id = 1;
                  cluster_id = 6;
                  inherit command;
                };
              })
              [
                "toggle" # Command mode, when routed to the coordinator.
                "remote_button_short_press" # Event mode.
              ];
          variables.lamps = [
            "light.office_floor_lamp"
            "light.kajplats_e12_cws_globe_800lm"
            "light.jar_0_fe6e"
          ];
          actions = [
            {
              # Decide once for all three lights, including mixed on/off states.
              action = "{{ 'light.turn_off' if expand(lamps) | selectattr('state', 'eq', 'on') | list | count > 0 else 'light.turn_on' }}";
              target.entity_id = "{{ lamps }}";
            }
          ];
          mode = "single";
        }
        {
          id = "living_room_covers_open_after_morning_golden_hour";
          alias = "Open Living Room covers after morning golden hour";
          triggers = [
            {
              trigger = "sun.golden_hour_ended";
              options.period = "morning";
            }
          ];
          actions = [
            {
              action = "cover.open_cover";
              # Resolve the area by name so its internal ID need not be hardcoded.
              target.area_id = "{{ area_id('Living Room') }}";
            }
          ];
          mode = "single";
        }
        {
          id = "living_room_covers_close_at_evening_golden_hour";
          alias = "Close Living Room covers at evening golden hour";
          triggers = [
            {
              trigger = "sun.golden_hour_started";
              options.period = "evening";
            }
          ];
          actions = [
            {
              action = "cover.close_cover";
              target.area_id = "{{ area_id('Living Room') }}";
            }
          ];
          mode = "single";
        }
      ];
      homeassistant = {
        name = "Home";
        unit_system = "metric";
        time_zone = config.time.timeZone;
      };
    };
  };

  # Install the service-account JSON before switching; see README.md.
  systemd.services.home-assistant.serviceConfig.LoadCredential = [
    "google-home.json:/persist/credentials/google-home.json"
  ];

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
    # Provision this root-only file as described in README.md before first start.
    unitConfig.ConditionPathExists = "/persist/credentials/eufy-security.json";
    serviceConfig = {
      User = "eufy-security";
      Group = "eufy-security";
      StateDirectory = "eufy-security";
      StateDirectoryMode = "0700";
      RuntimeDirectory = "eufy-security";
      RuntimeDirectoryMode = "0700";
      WorkingDirectory = "/var/lib/eufy-security";
      LoadCredential = "account.json:/persist/credentials/eufy-security.json";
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
        trustedDeviceName: "Home Assistant sci"
      }' "$CREDENTIALS_DIRECTORY/account.json" > "$RUNTIME_DIRECTORY/config.json"
      exec ${pkgs.eufy-security-ws}/bin/eufy-security-server \
        --host 127.0.0.1 --port 3000 --config "$RUNTIME_DIRECTORY/config.json"
    '';
  };

  networking.firewall.allowedTCPPorts = [ 8123 ];

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    wget
    firefox
    # Relocate ~/.cursor/extensions for both CLI and desktop launches.
    # Extensions start fresh under XDG data. Cursor may still create
    # ~/.cursor/argv.json; --extensions-dir does not relocate that file.
    (code-cursor.override {
      commandLineArgs = "--extensions-dir ${config.home-manager.users.sciyoshi.xdg.dataHome}/cursor/extensions";
    })
    chatgpt
    chromium
    ghostty
    git
    vim
    vscode
    slack
    signal-desktop
    spotify
    tailscale
    wofi
    gparted
    (wineWow64Packages.full.override {
      wineRelease = "staging";
      mingwSupport = true;
    })
    winetricks
    lutris
    umu-launcher
    xwayland-satellite
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?

  hardware.graphics = {
    enable = true;
  };

  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = false;
    # offload.enable = true;
    # offload.enableOffloadCmd = true;
    # nvidiaBusId = "PCI:10:0:0";
    # powerManagement.finegrained = true;
    open = false;
    nvidiaSettings = true;
    # package = config.boot.kernelPackages.nvidiaPackages.legacy_535;
  };

  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
  };

  programs.niri.enable = true;

  systemd.user.services.polkit-gnome-authentication-agent-1 = {
    description = "Polkit GNOME authentication agent";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "simple";
      Restart = "on-failure";
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
    };
  };

  programs.hyprland = {
    enable = true;
    withUWSM = true;
    xwayland.enable = true;
  };

}
