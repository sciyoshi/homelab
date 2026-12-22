_final: prev:
let
  inherit (prev) lib;
  build = "13595";
  rev = "3f463db4e79139350ce5ab235de63bcc4bb5efdd";
in
{
  # Drop this pin once nixpkgs includes Glimmer 1.5 vision (llama.cpp #35153).
  llama-cpp = (prev.llama-cpp.override { cudaSupport = true; }).overrideAttrs (old: {
    version = "b${build}";
    src = prev.fetchFromGitHub {
      owner = "ggml-org";
      repo = "llama.cpp";
      inherit rev;
      hash = "sha256-K94/xlgNIsQX6HbDGiHyvcIRzs8lbTITU9aQwc1uO9k=";
    };

    # Glimmer uses the CLI and API only. Skip the separately versioned chat UI.
    nativeBuildInputs = lib.remove prev.npmHooks.npmConfigHook old.nativeBuildInputs;
    npmDeps = null;
    preConfigure = "";
    cmakeFlags = old.cmakeFlags ++ [
      (lib.cmakeBool "LLAMA_USE_PREBUILT_UI" false)
      (lib.cmakeFeature "LLAMA_BUILD_NUMBER" build)
      (lib.cmakeFeature "LLAMA_BUILD_COMMIT" (builtins.substring 0 7 rev))
      # Only build CUDA kernels for sci's RTX 4080.
      (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" "89")
    ];
  });
}
