# description: betelgeuse, a llama.cpp fork for Qwen4-class MoE inference
{
  config,
  pkgs,
  inputs,
  ...
}:
let
  # The fork carries upstream llama.cpp's flake unchanged, so `.#cuda` is the
  # CUDA-enabled package built from the fork's source (the server target is
  # named `bel-server`). Qwen4 acceleration (BasinKV host-backed KV cache,
  # expert cache, DFlash2 speculative decoding) is compiled into the server
  # unconditionally; `LLAMA_BUILD_INKLING2_ENGINE` (default OFF) is only
  # needed for native Inkling 2 Mini safetensors.
  betelgeuse =
    inputs.betelgeuse.packages.${pkgs.stdenv.hostPlatform.system}.cuda.overrideAttrs
      (old: {
        # src/moe-uring.h includes <liburing.h> unconditionally, but the fork's
        # flake does not list liburing as a dependency, so the build fails
        # with "fatal error: liburing.h: No such file or directory".
        buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.liburing ];

        # Send the host and CUDA compilers through ccache so repeat builds of
        # betelgeuse are cheap.
        cmakeFlags = (old.cmakeFlags or [ ]) ++ [
          "-DCMAKE_C_COMPILER_LAUNCHER=${pkgs.ccache}/bin/ccache"
          "-DCMAKE_CXX_COMPILER_LAUNCHER=${pkgs.ccache}/bin/ccache"
          "-DCMAKE_CUDA_COMPILER_LAUNCHER=${pkgs.ccache}/bin/ccache"
          # The flake's pkgsCuda instance sets no cudaCapabilities, so nixpkgs
          # would emit device code for every architecture it knows about.
          # Target the RTX 4070 (Ada, sm_89) only. Appended last so it wins
          # over any earlier -DCMAKE_CUDA_ARCHITECTURES.
          "-DCMAKE_CUDA_ARCHITECTURES=89"
        ];
        env = (old.env or { }) // {
          CCACHE_DIR = toString config.programs.ccache.cacheDir;
          CCACHE_COMPRESS = "1";
          CCACHE_SLOPPINESS = "random_seed";
          CCACHE_UMASK = "007";
        };
      });
in
{
  # ccache comes from modules/global/ccache.nix (programs.ccache above);
  # it used to live alongside this module as ./ccache.nix.
  environment.systemPackages = [ betelgeuse ];
}
