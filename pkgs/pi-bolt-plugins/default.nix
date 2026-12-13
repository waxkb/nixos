{
  pkgs,
  ...
}:
let
  inherit (pkgs.piBoltPlugins) buildPiBoltPlugin fetchNpmPackage;

  # npm pins live in pins.json so ./update.sh can rewrite them from the
  # registry without touching Nix: npm publishes each tarball's SRI hash as
  # dist.integrity, which is the `hash` fetchNpmPackage takes.
  pins = builtins.fromJSON (builtins.readFile ./pins.json);

  # The unpacked package directory of a pinned npm package.
  npm =
    name:
    fetchNpmPackage {
      pname = name;
      inherit (pins.${name}) version hash;
    };

  # RTK's Pi extension: the same hooks/pi/rtk.ts that `rtk init` copies out of
  # the rtk source, taken from the source of the `rtk` package nixpkgs already
  # installs, so the extension and the binary it shells out to never drift.
  # Nothing to update here: a nixpkgs bump moves both.
  rtk = buildPiBoltPlugin {
    pname = "rtk";
    version = pkgs.rtk.version;
    # Only the one file: a plugin's tree is its whole source.
    src = pkgs.runCommandLocal "rtk-pi-extension-${pkgs.rtk.version}" { } ''
      mkdir -p $out/hooks/pi
      cp ${pkgs.rtk.src}/hooks/pi/rtk.ts $out/hooks/pi/rtk.ts
    '';
    entry = "hooks/pi/rtk.ts";
    # The extension runs `rtk rewrite` for every bash call; a launcher built
    # from this payload gets the binary on PATH by itself.
    runtimeInputs = [ pkgs.rtk ];
  };

  pi-context-view = buildPiBoltPlugin {
    pname = "pi-context-view";
    inherit (pins.pi-context-view) version;
    src = npm "pi-context-view";
    entry = "src/index.ts";
  };
  # Tokens/s meter in the status line; `/tps` opens its settings menu, which it
  # persists as a "tokenSpeed" block in ~/.pi/agent/settings.json. Its only
  # imports are Pi's own packages and node builtins, so no node_modules.
  pi-token-speed = buildPiBoltPlugin {
    pname = "pi-token-speed";
    inherit (pins.pi-token-speed) version;
    src = npm "pi-token-speed";
    entry = "src/index.ts";
  };
  # rpiv-ask-user-question really does import @juicesharp/rpiv-config
  # (config.ts), so it is pinned and staged as the plugin's own node_modules.
  # rpiv-config has no dependencies of its own; @juicesharp/rpiv-i18n is an
  # optional peer the extension probes for and does without (English UI).
  rpiv-ask-user-question = buildPiBoltPlugin {
    pname = "rpiv-ask-user-question";
    inherit (pins."@juicesharp/rpiv-ask-user-question") version;
    src = npm "@juicesharp/rpiv-ask-user-question";
    entry = "index.ts";
    nodeModules = pkgs.runCommandLocal "rpiv-ask-user-question-node_modules" { } ''
      mkdir -p $out/@juicesharp
      cp -r ${npm "@juicesharp/rpiv-config"}/. $out/@juicesharp/rpiv-config
    '';
  };
in
{
  inherit
    pi-context-view
    pi-token-speed
    rpiv-ask-user-question
    rtk
    ;
}
