{
  pkgs,
  config,
  lib,
  inputs,
  ...
}:
let
  agents = inputs.nix-ai-tools.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  home.packages = with agents; [
    agent-browser
    crush
    claude-code
    codex
    herdr
    herdr-core
  ];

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
    # Agent tooling: ~/.mcp-auth (mcp-remote), ~/.copilot, ~/.agent-desktop,
    # ~/.agent-browser runtime files.
    MCP_REMOTE_CONFIG_DIR = "${config.xdg.stateHome}/mcp-auth";
    COPILOT_HOME = "${config.xdg.dataHome}/copilot";
    AGENT_DESKTOP_HOME = "${config.xdg.stateHome}/agent-desktop";
    AGENT_BROWSER_SOCKET_DIR = "${config.xdg.stateHome}/agent-browser";
  };
  home.activation.createPiDirectories = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -m 0700 -p \
      ${lib.escapeShellArg config.home.sessionVariables.PI_CODING_AGENT_DIR} \
      ${lib.escapeShellArg config.home.sessionVariables.PI_CODING_AGENT_SESSION_DIR}
  '';
}
