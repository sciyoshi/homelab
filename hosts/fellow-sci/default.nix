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
  #   (import ../../overlays/mysql80.nix)
  # ];

  nixpkgs.overlays = [
    (import ../../overlays/herdr-app.nix specialArgs.inputs.nix-ai-tools)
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
    package = specialArgs.inputs.comin.packages.${pkgs.stdenv.hostPlatform.system}.comin;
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
  # Full Disk Access for ad-hoc signed binaries follows their code hash, so each
  # Comin store path change dropped the grant. Run Comin under a launcher at a
  # fixed path that is replaced only when its source changes; macOS attributes
  # Comin's file access to it. Grant Full Disk Access to the launcher once.
  launchd.daemons.comin.serviceConfig.ProgramArguments =
    let
      launcher = "/usr/local/libexec/comin-launcher";
    in
    lib.mkForce [
      "/bin/sh"
      "-c"
      "/bin/wait4path /nix/store && exec ${launcher} ${config.launchd.daemons.comin.command}"
    ];
  system.activationScripts.preActivation.text =
    let
      launcher = "/usr/local/libexec/comin-launcher";
      source = ../../overlays/comin-launcher.c;
      sourceHash = builtins.hashFile "sha256" source;
      build = pkgs.runCommandCC "comin-launcher" { } ''
        mkdir -p $out/bin
        $CC -O2 -Wall -Werror -o $out/bin/comin-launcher ${source}
      '';
    in
    ''
      if [ ! -x ${launcher} ] || [ "$(cat ${launcher}.source 2>/dev/null)" != ${sourceHash} ]; then
        echo "installing ${launcher}; grant it Full Disk Access" >&2
        mkdir -p /usr/local/libexec
        install -o root -g wheel -m 0755 ${build}/bin/comin-launcher ${launcher}.tmp
        mv -f ${launcher}.tmp ${launcher}
        echo ${sourceHash} > ${launcher}.source
      fi
    '';

  home-manager.users.sciyoshi.home.packages = [ pkgs.herdr-app ];
  # Hunk falls back to ~/.hunk for its broker runtime files when
  # XDG_RUNTIME_DIR is unset, which is always the case on macOS.
  home-manager.users.sciyoshi.home.sessionVariables.HUNK_RUNTIME_DIR =
    "/Users/sciyoshi/.local/state/hunk/runtime";
  programs.zsh.enable = true;

  # GUI apps do not source Home Manager's shell session variables. Set them in
  # the GUI login agent: launchd.user.envVariables fails from a system daemon.
  launchd.user.agents.session-environment = {
    script = lib.concatStringsSep "\n" (
      lib.mapAttrsToList
        (name: value: "/bin/launchctl setenv ${lib.escapeShellArg name} ${lib.escapeShellArg value}")
        {
          # GUI apps, editors, and their language servers or agents only see
          # these; zsh-only variables let them recreate ~/.cargo, ~/.npm, etc.
          inherit (config.home-manager.users.sciyoshi.home.sessionVariables)
            CLAUDE_CONFIG_DIR
            CARGO_HOME
            RUSTUP_HOME
            NPM_CONFIG_CACHE
            NPM_CONFIG_USERCONFIG
            DOCKER_CONFIG
            GRADLE_USER_HOME
            MCP_REMOTE_CONFIG_DIR
            COPILOT_HOME
            ;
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
      # Finder still writes .DS_Store locally; keep it off shares and USB drives.
      "com.apple.desktopservices" = {
        DSDontWriteNetworkStores = true;
        DSDontWriteUSBStores = true;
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
