{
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
    "grok-build-app"
    "antigravity-cli"
    "gitbutler"
    "mysqlworkbench"
    "zed@preview"
  ];

  homebrew.masApps = {
    Slack = 803453959;
    Tailscale = 1475387142;
  };
}
