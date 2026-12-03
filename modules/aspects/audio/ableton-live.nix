{ inputs, ... }:
{
  flake-file.inputs.ableton-linux = {
    # Pinned: every bump recompiles patched Wine from source.
    url = "github:shibco/ableton-linux/1b1f596d17bb86675117f2ec315acd21b143e88c";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  # Provides ableton-live / ableton-wine + desktop entry. The prefix stays mutable, so run
  # `ableton-setup` once (and after bumps) to create it and install Live from the zip below.
  den.aspects.ableton-live.homeManager =
    { pkgs, ... }:
    let
      ableton = inputs.ableton-linux.packages.${pkgs.stdenv.hostPlatform.system}.default;
      version = "12.4.6";
      zipName = "ableton_live_suite_${version}_64.zip";

      # A directory holding the real zip: setup-prefix.sh finds it with `find -type f`, which skips symlinks.
      installerDir = pkgs.fetchurl {
        url = "https://cdn-downloads.ableton.com/channels/${version}/${zipName}";
        hash = "sha256-wu7oCCBX+PjrLDnXjtTREwwJSeHo86xbz6x792/+6Q0=";
        recursiveHash = true;
        downloadToTemp = true;
        postFetch = ''
          mkdir $out
          mv $downloadedFile $out/${zipName}
        '';
      };

      ableton-setup = pkgs.writeShellScriptBin "ableton-setup" ''
        export ABLETON_LIVE_AUTOINSTALL=1 ABLETON_INSTALLER_DIR=${installerDir}
        exec ${ableton}/share/ableton-wine/scripts/setup-prefix.sh "$@"
      '';
    in
    {
      home.packages = [
        ableton
        ableton-setup
      ];
    };
}
