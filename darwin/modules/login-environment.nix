# GUI apps do not source Home Manager's shell session variables. Set them in
# the GUI login agent. Do not use launchd.user.envVariables: it runs
# `launchctl setenv` in the system session during background activation, which
# SIP blocks.
{ config, lib, ... }:
let
  home = config.home-manager.users.sciyoshi;
in
{
  launchd.user.agents.session-environment = {
    script = lib.concatStringsSep "\n" (
      lib.mapAttrsToList
        (name: value: "/bin/launchctl setenv ${lib.escapeShellArg name} ${lib.escapeShellArg value}")
        {
          # GUI apps, editors, and their language servers or agents only see
          # these; zsh-only variables let them recreate ~/.cargo, ~/.npm, etc.
          inherit (home.home.sessionVariables)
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
          XDG_CONFIG_HOME = home.xdg.configHome;
          XDG_DATA_HOME = home.xdg.dataHome;
          XDG_CACHE_HOME = home.xdg.cacheHome;
          XDG_STATE_HOME = home.xdg.stateHome;
        }
    );
    serviceConfig.RunAtLoad = true;
  };
}
