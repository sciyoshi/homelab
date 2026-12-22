inputs: final: prev:
let
  integration = inputs.eufy-security;
  bridge = inputs.eufy-security-ws;
  manifest = final.lib.importJSON "${integration}/custom_components/eufy_security/manifest.json";
in
{
  home-assistant-custom-components = prev.home-assistant-custom-components.extend (
    _: _: {
      eufy_security = final.buildHomeAssistantComponent {
        owner = "fuatakgun";
        domain = "eufy_security";
        src = integration;
        inherit (manifest) version;
        # Auto can send 4K H.265 and stale codec metadata. Wait for a full header
        # and reconnect go2rtc on codec changes. Browser playback needs H.264.
        # Keep the 1080p cap and even width for portrait E340 video or FFmpeg
        # fails with "width not divisible by 2". Avoid upscaling smaller feeds.
        patches = [ ./eufy-security-h264.patch ];
        dependencies = with final.home-assistant.python3Packages; [
          aiortsp
          websocket-client
        ];
        # Use nixpkgs' compatible websocket-client 1.9 instead of the upstream 1.8 pin.
        ignoreVersionRequirement = [ "websocket-client" ];
        meta = {
          description = "Eufy Security integration for Home Assistant";
          homepage = "https://github.com/fuatakgun/eufy_security";
          license = final.lib.licenses.mit;
        };
      };
    }
  );

  eufy-security-ws = final.buildNpmPackage {
    pname = "eufy-security-ws";
    src = bridge;
    inherit (final.lib.importJSON "${bridge}/package.json") version;
    npmDeps = final.importNpmLock { npmRoot = bridge; };
    npmConfigHook = final.importNpmLock.npmConfigHook;
    meta = {
      description = "WebSocket bridge for Eufy Security devices";
      homepage = "https://github.com/bropat/eufy-security-ws";
      license = final.lib.licenses.mit;
      mainProgram = "eufy-security-server";
    };
  };
}
