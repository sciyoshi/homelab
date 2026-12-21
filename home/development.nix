{
  pkgs,
  config,
  lib,
  inputs,
  ...
}:
let
  flox = inputs.flox.packages.${pkgs.stdenv.hostPlatform.system}.default;
  floxPackage =
    if pkgs.stdenv.hostPlatform.isLinux then
      (flox.pkgsFor.extend (import ../overlays/flox-ld-floxlib.nix inputs.flox)).flox
    else
      flox;
in
{
  home.packages = with pkgs; [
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
  ];

  # npm puts its cache, logs, and update-notifier state in ~/.npm by default.
  # Keep that disposable data in XDG cache, and use a mutable XDG npmrc
  # instead of ~/.npmrc (it can contain registry credentials).
  home.sessionVariables.NPM_CONFIG_CACHE = "${config.xdg.cacheHome}/npm";
  home.sessionVariables.NPM_CONFIG_USERCONFIG = "${config.xdg.configHome}/npm/npmrc";
  home.activation.createNpmConfigDirectory = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -m 0700 -p ${lib.escapeShellArg "${config.xdg.configHome}/npm"}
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

  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;
  };
}
