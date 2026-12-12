# Pi-Bolt plugins compiled into the launcher, replacing what used to be
# installed by hand into ~/.pi/agent (settings.json "packages" entries, and the
# extension file `rtk init --agent pi --global` writes).
#
# Recipes: docs/guides/plugins.md in Pi-Bolt.nix. `pkgs` here is a nixpkgs
# instance with inputs.pi-bolt-nix.overlays.default applied, so the builders
# come from its plugin scope.
{
  pkgs,
  ...
}:
let
  inherit (pkgs.piBoltPlugins) buildPiBoltPlugin fetchNpmPackage;

  # RTK's Pi extension: the same hooks/pi/rtk.ts that `rtk init` copies out of
  # the rtk source, taken from the source of the `rtk` package nixpkgs already
  # installs, so the extension and the binary it shells out to never drift.
  # Subset to the one file, since the plugin's tree is its whole source.
  rtk = buildPiBoltPlugin {
    pname = "rtk";
    version = pkgs.rtk.version;
    src = pkgs.runCommandLocal "rtk-pi-extension-${pkgs.rtk.version}" { } ''
      mkdir -p $out/hooks/pi
      cp ${pkgs.rtk.src}/hooks/pi/rtk.ts $out/hooks/pi/rtk.ts
    '';
    entry = "hooks/pi/rtk.ts";
    # The extension runs `rtk rewrite` for every bash call; a launcher built
    # from this payload gets the binary on PATH by itself.
    runtimeInputs = [ pkgs.rtk ];
  };

  pi-context-usage = buildPiBoltPlugin {
    pname = "pi-context-usage";
    version = "2.1.1";
    src = fetchNpmPackage {
      pname = "pi-context-usage";
      version = "2.1.1";
      hash = "sha512-KGdflXthPrxH9+ymlGnxjKiiyQxFs3Q2y+ZhulLaBO9S8cyogDtfHsgM94k+HFn9lZ4gvha6QXYU5/FO645yvA==";
    };
    entry = "src/index.ts";
  };

  # rpiv-ask-user-question is a real dependency (config.ts imports it), so it
  # is pinned and staged as the plugin's own node_modules. It has no
  # dependencies of its own; @juicesharp/rpiv-i18n is an optional peer the
  # extension probes for and falls back to English without.
  rpiv-config = fetchNpmPackage {
    pname = "@juicesharp/rpiv-config";
    version = "2.16.0";
    hash = "sha512-T4nN/hlBYhPABUZubxDUj6nW0i+aRBjagHy3GmqJcEzHVpnLMR32V7EDDAwV7d98nmOkcuSdQi7RZPtMwt6VpA==";
  };

  rpiv-ask-user-question = buildPiBoltPlugin {
    pname = "rpiv-ask-user-question";
    version = "2.16.0";
    src = fetchNpmPackage {
      pname = "@juicesharp/rpiv-ask-user-question";
      version = "2.16.0";
      hash = "sha512-xUXndMiLYYIIvQX9DWL357796Ub7Ji/3d1NTNtZ/kH1tUvGingJvWoBSxS2FaUgAOLPU0QK/zG4tvuBEQ3lQ8w==";
    };
    entry = "index.ts";
    nodeModules = pkgs.runCommandLocal "rpiv-ask-user-question-node_modules" { } ''
      mkdir -p $out/@juicesharp
      cp -r ${rpiv-config}/. $out/@juicesharp/rpiv-config
    '';
  };
in
{
  inherit
    pi-context-usage
    rpiv-ask-user-question
    rtk
    ;
}
