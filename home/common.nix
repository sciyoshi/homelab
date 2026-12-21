{
  pkgs,
  config,
  lib,
  specialArgs,
  ...
}:
let
  flox = specialArgs.inputs.flox.packages.${pkgs.stdenv.hostPlatform.system}.default;
  floxPackage =
    if pkgs.stdenv.hostPlatform.isLinux then
      (flox.pkgsFor.extend (import ../overlays/flox-ld-floxlib.nix specialArgs.inputs.flox)).flox
    else
      flox;
in
{
  home.packages =
    with pkgs;
    [
      awscli2
      borgbackup
      bun
      caddy
      envsubst
      fastmod
      fd
      fresh-editor
      gh
      jq
      maturin
      micro
      mkcert
      ngrok
      nil
      nixfmt
      nodejs_24
      postgresql
      nssTools
      pre-commit
      process-compose
      ripgrep
      sops
      stern
      tig
      uv
      python314
      xh
      xz
      yq-go
      zstd
      rustup
      floxPackage
      specialArgs.inputs.nix-ai-tools.packages.${pkgs.stdenv.hostPlatform.system}.agent-browser
      specialArgs.inputs.nix-ai-tools.packages.${pkgs.stdenv.hostPlatform.system}.crush
      specialArgs.inputs.nix-ai-tools.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
      specialArgs.inputs.nix-ai-tools.packages.${pkgs.stdenv.hostPlatform.system}.codex
      specialArgs.inputs.nix-ai-tools.packages.${pkgs.stdenv.hostPlatform.system}.herdr
      specialArgs.inputs.nix-ai-tools.packages.${pkgs.stdenv.hostPlatform.system}.herdr-core
    ]
    ++ (
      if !pkgs.stdenv.hostPlatform.isAarch64 || pkgs.stdenv.hostPlatform.isDarwin then
        [
          aws-vault
          just
          kubectl
          kubectx
          pinentry-curses
        ]
      else
        [ ]
    );

  # xdg.enable = true;

  # npm puts its cache, logs, and update-notifier state in ~/.npm by default.
  # Keep that disposable data in XDG cache, and use a mutable XDG npmrc
  # instead of ~/.npmrc (it can contain registry credentials).
  home.sessionVariables.NPM_CONFIG_CACHE = "${config.xdg.cacheHome}/npm";
  home.sessionVariables.NPM_CONFIG_USERCONFIG = "${config.xdg.configHome}/npm/npmrc";
  home.activation.createNpmConfigDirectory = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -m 0700 -p ${lib.escapeShellArg "${config.xdg.configHome}/npm"}
  '';

  # Claude Code normally uses ~/.claude/ plus the separate ~/.claude.json.
  # CLAUDE_CONFIG_DIR moves both into one XDG data directory, including
  # credentials, sessions, and plugins; global state becomes claude/.claude.json.
  # Existing data is not copied: preserve ~/.claude's contents here and place
  # ~/.claude.json inside this directory before restarting to retain sign-in.
  home.sessionVariables.CLAUDE_CONFIG_DIR = "${config.xdg.dataHome}/claude";
  home.activation.createClaudeHome = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -m 0700 -p ${lib.escapeShellArg config.home.sessionVariables.CLAUDE_CONFIG_DIR}
  '';

  # CODEX_HOME relocates ~/.codex as a unit: config, credentials, skills, and
  # sessions remain together under XDG data. Existing Codex data is not copied.
  # Export through Home Manager so GUI-launched agents inherit this path too.
  home.sessionVariables.CODEX_HOME = "${config.xdg.dataHome}/codex";
  home.activation.createCodexHome = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -m 0700 -p ${lib.escapeShellArg config.home.sessionVariables.CODEX_HOME}
  '';

  # Pi uses ~/.pi/agent by default. Keep its config/assets under XDG config
  # and new session transcripts under XDG state; do not import the old agent.
  home.sessionVariables = {
    PI_CODING_AGENT_DIR = "${config.xdg.configHome}/pi/agent";
    PI_CODING_AGENT_SESSION_DIR = "${config.xdg.stateHome}/pi/sessions";
  };
  home.activation.createPiDirectories = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -m 0700 -p \
      ${lib.escapeShellArg config.home.sessionVariables.PI_CODING_AGENT_DIR} \
      ${lib.escapeShellArg config.home.sessionVariables.PI_CODING_AGENT_SESSION_DIR}
  '';

  # Tool homes that would otherwise land in ~. These use home.sessionVariables
  # (not zsh-only variables) so bash and agent shells see them too; the ones
  # GUI apps need are also exported through launchd on fellow-sci.
  # Existing data is not moved.
  home.sessionVariables = {
    # Rust: ~/.cargo, ~/.rustup.
    CARGO_HOME = "${config.xdg.dataHome}/cargo";
    RUSTUP_HOME = "${config.xdg.dataHome}/rustup";
    # REPL histories: ~/.psql_history, ~/.python_history (Python 3.13+),
    # ~/.ipython.
    PSQL_HISTORY = "${config.xdg.stateHome}/psql_history";
    PYTHON_HISTORY = "${config.xdg.stateHome}/python/history";
    IPYTHONDIR = "${config.xdg.configHome}/ipython";
    # Cloud and container CLIs: ~/.docker, ~/.kube, ~/.lima, ~/.pulumi,
    # ~/.modal.toml, ~/.supabase, ~/.dolt (Dolt appends .dolt itself).
    DOCKER_CONFIG = "${config.xdg.configHome}/docker";
    KUBECONFIG = "${config.xdg.configHome}/kube/config";
    KUBECACHEDIR = "${config.xdg.cacheHome}/kube";
    LIMA_HOME = "${config.xdg.dataHome}/lima";
    PULUMI_HOME = "${config.xdg.dataHome}/pulumi";
    MODAL_CONFIG_PATH = "${config.xdg.configHome}/modal/modal.toml";
    SUPABASE_HOME = "${config.xdg.dataHome}/supabase";
    DOLT_ROOT_PATH = "${config.xdg.dataHome}/dolt";
    # Build tools: ~/.gradle, ~/.yarn.
    GRADLE_USER_HOME = "${config.xdg.dataHome}/gradle";
    YARN_PREFIX = "${config.home.homeDirectory}/.local";
    YARN_GLOBAL_FOLDER = "${config.xdg.dataHome}/yarn/berry";
    # Agent tooling: ~/.mcp-auth (mcp-remote), ~/.copilot, ~/.agent-desktop,
    # ~/.agent-browser runtime files.
    MCP_REMOTE_CONFIG_DIR = "${config.xdg.stateHome}/mcp-auth";
    COPILOT_HOME = "${config.xdg.dataHome}/copilot";
    AGENT_DESKTOP_HOME = "${config.xdg.stateHome}/agent-desktop";
    AGENT_BROWSER_SOCKET_DIR = "${config.xdg.stateHome}/agent-browser";
  };
  # Python, Dolt, and Modal require these directories to exist already.
  home.activation.createToolDirectories = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p \
      ${lib.escapeShellArg "${config.xdg.stateHome}/python"} \
      ${lib.escapeShellArg config.home.sessionVariables.DOLT_ROOT_PATH}
    run mkdir -m 0700 -p ${lib.escapeShellArg "${config.xdg.configHome}/modal"}
  '';

  # Go writes its module cache to ~/go by default. The Go env file is read by
  # every go binary (devshells, GUI-launched gopls) without installing Go here.
  programs.go = {
    enable = true;
    package = null;
    env = {
      GOPATH = "${config.xdg.dataHome}/go";
      GOMODCACHE = "${config.xdg.cacheHome}/go/mod";
    };
  };

  programs.gpg = {
    enable = true;
    # Start a new keyring under XDG data instead of ~/.gnupg. Home Manager
    # exports GNUPGHOME, creates this directory with mode 0700, and shares
    # this path with its gpg-agent module if that is enabled later.
    homedir = "${config.xdg.dataHome}/gnupg";
  };

  # Vim reads this XDG vimrc and writes fresh state instead of ~/.viminfo.
  # Keep the usual defaults; no legacy viminfo is imported.
  xdg.configFile."vim/vimrc".text = ''
    source $VIMRUNTIME/defaults.vim
    call mkdir('${config.xdg.stateHome}/vim', 'p', 0700)
    let &viminfofile = '${config.xdg.stateHome}/vim/viminfo'
  '';

  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;
  };

  programs.ssh.enable = true;
  programs.ssh.enableDefaultConfig = false;
  programs.ssh.settings."*" = {
    ForwardAgent = true;
    SendEnv = [ "ZELLIJ" ];
    IdentityAgent =
      if pkgs.stdenv.hostPlatform.isDarwin then
        "\"~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock\""
      else
        null;

    #extraConfig = ''
    #  SendEnv ZELLIJ
    #  ${pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
    #    IdentityAgent "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
    #  ''}
    #'';
  };

  # services.gpg-agent = {
  #   enable = true;
  #   pinentryFlavor = "curses";
  # };

  # programs.gitui.enable = true;
}
