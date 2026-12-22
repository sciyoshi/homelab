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
        # Eufy Auto streaming can select H.265; expose H.264 for HA browsers.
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
