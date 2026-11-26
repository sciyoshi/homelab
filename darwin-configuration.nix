{
  config,
  lib,
  pkgs,
  specialArgs,
  ...
}:
{
  determinateNix.enable = true;

  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.permittedInsecurePackages = [
    "nodejs-16.20.0"
  ];

  system.stateVersion = 5;

  system.primaryUser = "sciyoshi";

  documentation.enable = false;

  # nixpkgs.overlays = [
  #   (import ./overlays/mysql80.nix)
  # ];

  nixpkgs.overlays = [
    (import ./overlays/herdr-app.nix specialArgs.inputs.nix-ai-tools)
    (_: prev: {
      direnv = prev.direnv.overrideAttrs (_: {
        doCheck = false;
      });
    })
  ];

  environment.systemPackages = [
    pkgs.cachix
    pkgs.nixfmt
    pkgs.nil
    pkgs.python313
    # Lima manages standalone VMs; Colima manages the container VM.
    # docker-client includes Compose and Buildx.
    pkgs.lima
    pkgs.colima
    pkgs.docker-client
    pkgs.docker-credential-helpers
    pkgs.podman
    pkgs.podman-compose
    specialArgs.inputs.flox.packages.${pkgs.stdenv.hostPlatform.system}.default
    # pkgs.mysql80
    pkgs.apacheKafka
    pkgs.python311Packages.supervisor
    pkgs.ffmpeg
    pkgs.bun
    pkgs.just
    pkgs.process-compose
    pkgs.less
    pkgs.ghostty-bin
    pkgs._1password-cli
    pkgs.gogcli
  ];

  fonts = {
    packages = with pkgs; [
      fira-code
      fira-code-symbols
      noto-fonts
      victor-mono
      nerd-fonts.victor-mono
      nerd-fonts.fira-code
      monaspace
    ];
  };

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

  nix.nixPath = [ "nixpkgs=${specialArgs.inputs.nixpkgs}" ];
  nix.registry.nixpkgs.flake = specialArgs.inputs.nixpkgs;
  # nix.linux-builder.enable = true;
  # nix.linux-builder.systems = [ "aarch64-linux" ];

  # Eligible local testing-fellow-sci commits take precedence over GitHub.
  services.comin = {
    enable = true;
    # nix-darwin removed the deprecated activate-user script.
    package =
      specialArgs.inputs.comin.packages.${pkgs.stdenv.hostPlatform.system}.comin.overrideAttrs
        (old: {
          patches = (old.patches or [ ]) ++ [ ./overlays/comin-optional-activate-user.patch ];
        });
    hostname = "fellow-sci";
    exporter.listen_address = "127.0.0.1";
    # macOS has no Linux-style users group; allow this Mac's administrators.
    grpc.unix_socket_group = "admin";
    remotes = [
      {
        name = "local";
        url = "/Users/sciyoshi/.setup";
        poller.period = 5;
      }
      {
        name = "origin";
        url = "https://github.com/sciyoshi/homelab.git";
        poller.period = 300;
      }
    ];
  };
  # Comin's upstream module reads nix.package, which Determinate disables.
  # Keep macOS tools available for activation, including the legacy user script.
  launchd.daemons.comin.serviceConfig.EnvironmentVariables = lib.mkForce {
    PATH = lib.concatStringsSep ":" [
      (lib.makeBinPath [
        "/nix/var/nix/profiles/default"
        pkgs.git
        pkgs.openssh
      ])
      "/usr/bin"
      "/bin"
      "/usr/sbin"
      "/sbin"
    ];
  };

  # Debug output for specialArgs
  # _debug = builtins.trace "specialArgs: ${builtins.toJSON specialArgs}" null;
  home-manager.useGlobalPkgs = true;
  # home-manager.useUserPackages = true;
  home-manager.extraSpecialArgs = {
    inherit (specialArgs) inputs;
  };

  home-manager.users.sciyoshi = {
    imports = [ ./home ];
    home.packages = [
      pkgs.herdr-app
    ];
  };
  programs.zsh.enable = true;

  # GUI apps do not source Home Manager's shell session variables. Set them in
  # the GUI login agent: launchd.user.envVariables fails from a system daemon.
  launchd.user.agents.session-environment = {
    script = lib.concatStringsSep "\n" (
      lib.mapAttrsToList
        (name: value: "/bin/launchctl setenv ${lib.escapeShellArg name} ${lib.escapeShellArg value}")
        {
          inherit (config.home-manager.users.sciyoshi.home.sessionVariables) CLAUDE_CONFIG_DIR;
          XDG_CONFIG_HOME = "/Users/sciyoshi/.config";
          XDG_DATA_HOME = "/Users/sciyoshi/.local/share";
          XDG_CACHE_HOME = "/Users/sciyoshi/.cache";
          XDG_STATE_HOME = "/Users/sciyoshi/.local/state";
        }
    );
    serviceConfig.RunAtLoad = true;
  };

  system.defaults = {
    dock = {
      autohide = true;
      autohide-delay = 0.0;
      dashboard-in-overlay = true;
      wvous-br-corner = 1;
      wvous-bl-corner = 1;
      wvous-tr-corner = 1;
      wvous-tl-corner = 1;
    };
    finder = {
      AppleShowAllExtensions = true;
      FXPreferredViewStyle = "Nlsv";
      QuitMenuItem = true;
      ShowPathbar = true;
      ShowStatusBar = true;
      _FXShowPosixPathInTitle = true;
    };
    LaunchServices = {
      LSQuarantine = false;
    };
    NSGlobalDomain = {
      NSDisableAutomaticTermination = true;
      NSNavPanelExpandedStateForSaveMode = true;
      NSAutomaticSpellingCorrectionEnabled = false;
      NSAutomaticCapitalizationEnabled = false;
      NSAutomaticDashSubstitutionEnabled = false;
      NSAutomaticPeriodSubstitutionEnabled = false;
      NSAutomaticQuoteSubstitutionEnabled = false;
      "com.apple.swipescrolldirection" = false;
    };
    CustomUserPreferences = {
      "com.apple.HIToolbox" = {
        AppleFnUsageType = 0;
      };
    };
  };

  security.pam.services.sudo_local.touchIdAuth = true;

  homebrew.enable = true;
  homebrew.global.brewfile = true;
  homebrew.onActivation.autoUpdate = true;
  homebrew.brews = [
    "beads"
  ];
  homebrew.casks = [
    "visual-studio-code"
    "firefox"
    "google-chrome"
    "spotify"
    "rectangle"
    "kitty"
    "figma"
    "discord"
    "vlc"
    "signal"
    "linear"
    "docker-desktop"
    "transmission-remote-gui"
    "adobe-acrobat-reader"
    "1password"
    "obsidian"
    "ollama-app"
    "lm-studio"
    "cursor"
    "antigravity-cli"
    "gitbutler"
    "mysqlworkbench"
    "zed@preview"
  ];

  homebrew.masApps = {
    Slack = 803453959;
    Tailscale = 1475387142;
  };

  users.users.sciyoshi = {
    uid = 501;
    name = "sciyoshi";
    home = "/Users/sciyoshi";
  };

  services.dnsmasq.enable = true;
  environment.etc."dnsmasq.conf".text = ''
    listen-address=127.0.0.1
    port=53
    address=/sci.fellow.dev/127.0.0.1
    address=/sci.fellow.dev/::1
    # Colima openshell's shared VM address; HTTPS is served by Traefik.
    local=/sci-agents.fellow.dev/
    address=/sci-agents.fellow.dev/192.168.64.3
  '';
  environment.etc."resolver/sci-agents.fellow.dev".text = ''
    nameserver 127.0.0.1
  '';
}
