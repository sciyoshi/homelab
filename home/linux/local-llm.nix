{
  pkgs,
  lib,
  config,
  ...
}:
let
  llamaCpp = pkgs.llama-cpp;
  # Keep weights on the data drive and out of the Nix store.
  dataRoot = toString config.homelab.localLLM.dataRoot;
  modelsDir = config.home.sessionVariables.GGUF_MODELS_DIR;
  dataRootMessage = lib.escape [ "\\" "\"" "$" "`" ] dataRoot;
  glimmerDir = "${modelsDir}/unsloth/Muse-Glimmer-1.5-30B-GGUF";
  glimmerModel = "${glimmerDir}/Muse-Glimmer-1.5-30B-UD-Q4_K_XL.gguf";
  glimmerProjector = "${glimmerDir}/mmproj-Muse-Glimmer-1.5-30B-Q8_0.gguf";
  glimmerPort = 9931;
  glimmerContext = 32768;
in
{
  options.homelab.localLLM.dataRoot = lib.mkOption {
    type = lib.types.externalPath;
    description = "Mount point containing dev/ai/models.";
  };

  config = {
    home.sessionVariables.GGUF_MODELS_DIR = lib.mkDefault "${dataRoot}/dev/ai/models";

    # Pi's non-interactive mode needs an explicit model entry for the local server.
    xdg.configFile."pi/agent/models.json".text = builtins.toJSON {
      providers.local = {
        baseUrl = "http://127.0.0.1:${toString glimmerPort}/v1";
        api = "openai-completions";
        apiKey = "local"; # Placeholder for Pi. The loopback server has no API key.
        models = [
          {
            id = "glimmer";
            name = "Muse Glimmer 1.5 30B";
            input = [
              "text"
              "image"
            ];
            contextWindow = glimmerContext;
            maxTokens = 8192;
            compat = {
              supportsDeveloperRole = false;
              supportsStore = false;
              maxTokensField = "max_tokens";
            };
          }
        ];
      };
    };

    home.packages = [
      llamaCpp
      pkgs.huggingface-cli
      pkgs.nvtop
      (pkgs.writeShellApplication {
        name = "glimmer";
        text = ''
          model=${lib.escapeShellArg glimmerModel}
          projector=${lib.escapeShellArg glimmerProjector}
          if [[ ! -r "$model" ]]; then
            echo "Cannot read $model. Check ${dataRootMessage} and the GGUF download." >&2
            exit 1
          fi
          # Let llama.cpp fit layers to free VRAM, leaving room for the desktop.
          args=(--offline -m "$model" --fit-target 1024 -fa on --reasoning-effort low)
          # Keep the vision encoder in system memory on the 16 GiB 4080.
          if [[ -r "$projector" ]]; then
            args+=(--mmproj "$projector" --no-mmproj-offload)
          else
            echo "Text only. Cannot read $projector." >&2
          fi
          if [[ ''${1:-} == serve ]]; then
            shift
            # Pi reserves 16K tokens for compaction. Quantize the KV cache to fit 32K.
            exec ${llamaCpp}/bin/llama-server "''${args[@]}" \
              --host 127.0.0.1 --port ${toString glimmerPort} --alias glimmer \
              --no-ui --cors-origins localhost --parallel 1 -c ${toString glimmerContext} \
              -ub 256 -ctk q8_0 -ctv q8_0 "$@"
          fi
          exec ${llamaCpp}/bin/llama-cli "''${args[@]}" -c 8192 --show-timings "$@"
        '';
      })
    ];

    # CUDA regenerates JIT kernels here instead of ~/.nv/ComputeCache.
    home.sessionVariables.CUDA_CACHE_PATH = "${config.xdg.cacheHome}/nvidia/ComputeCache";
    home.activation.createCudaCache = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p ${lib.escapeShellArg config.home.sessionVariables.CUDA_CACHE_PATH}
    '';
  };
}
