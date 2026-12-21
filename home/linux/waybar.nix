{
  programs.waybar = {
    enable = true;
    systemd.enable = true;

    settings.mainBar = {
      layer = "top";
      position = "top";
      height = 34;
      spacing = 8;

      modules-left = [
        "niri/workspaces"
        "niri/window"
      ];
      modules-right = [
        "pulseaudio"
        "network"
        "cpu"
        "memory"
        "tray"
        "clock"
      ];

      "niri/workspaces" = {
        format = "{icon}";
        format-icons = {
          active = "●";
          default = "○";
        };
      };

      "niri/window" = {
        format = "{}";
        max-length = 60;
      };

      pulseaudio = {
        format = "VOL {volume}%";
        format-muted = "VOL muted";
        on-click = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
        on-scroll-up = "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+";
        on-scroll-down = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-";
      };

      network = {
        format-wifi = "{essid}  {signalStrength}%";
        format-ethernet = "Ethernet";
        format-disconnected = "Offline";
        tooltip-format = "{ifname}: {ipaddr}/{cidr}";
      };

      cpu = {
        format = "CPU {usage}%";
        interval = 5;
      };

      memory = {
        format = "MEM {percentage}%";
        interval = 5;
      };

      tray.spacing = 8;

      clock = {
        format = "{:%a %b %d  %H:%M}";
        tooltip-format = "<big>{:%Y-%m-%d}</big>\n<tt>{calendar}</tt>";
      };
    };

    style = ''
      * {
        border: none;
        border-radius: 0;
        font-family: "FiraCode Nerd Font";
        font-size: 13px;
        min-height: 0;
      }

      window#waybar {
        background: rgba(24, 24, 32, 0.94);
        color: #e6e1e5;
      }

      #workspaces button {
        padding: 0 7px;
        color: #817f8a;
      }

      #workspaces button.active {
        color: #c4b5fd;
      }

      #workspaces button:hover {
        background: #353442;
        color: #ffffff;
      }

      #window {
        color: #b8b4c0;
      }

      #pulseaudio,
      #network,
      #cpu,
      #memory,
      #tray,
      #clock {
        padding: 0 7px;
      }

      #clock {
        margin-right: 6px;
        color: #ffffff;
        font-weight: bold;
      }

      #network.disconnected,
      #pulseaudio.muted {
        color: #f2a7a7;
      }
    '';
  };
}
