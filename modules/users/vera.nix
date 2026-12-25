{
  den,
  lib,
  inputs,
  ...
}:
{
  flake-file.inputs.anki-mcp-server = {
    url = "github:ankimcp/anki-mcp-server-addon/v0.42.0";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.vera = {
    includes = [
      den.provides.define-user
      (den.provides.user-shell "zsh")
      den.aspects.syncthing
      (
        { host, ... }:
        {
          includes = lib.optionals host.desktop (
            with den.aspects;
            [
              bitwig-studio
              dj
              rekordbox
              windows-vst
              native-vst-plugins
              davinci
              varnam
              gaming
              games
              crypto
              messaging
            ]
          );
        }
      )
    ];

    homeManager =
      { pkgs, host, ... }:
      {
        home.packages = lib.optionals host.desktop (
          with pkgs;
          [
            handbrake
            avidemux
            seahorse
            immich-go
            r2modman
            blender
            intiface-central
            deluge
            proton-vpn
          ]
        );

        programs.anki = {
          enable = host.desktop;
          addons =
            with pkgs.ankiAddons;
            [
              anki-connect
              fsrs4anki-helper
              review-heatmap
              advanced-browser
            ]
            ++ [ inputs.anki-mcp-server.packages.${pkgs.stdenv.hostPlatform.system}.addon ];
        };
      };

    user = {
      # Traverse-only, so work's ~/Music symlink (hericium.nix) can reach /home/vera/Music.
      homeMode = "711";
      extraGroups = [
        "video"
        "audio"
        "wheel"
        "render"
        "networkmanager"
        "secrets"
        "docker"
      ];
    };
  };
}
