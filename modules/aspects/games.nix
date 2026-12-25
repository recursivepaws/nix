{ inputs, lib, ... }:
{
  flake-file.inputs.steam-config-nix = {
    url = "github:different-name/steam-config-nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  # Per-game Steam config, keyed by App ID.
  # NOTE: steam-config-nix can't install games, so install each once from Steam first.
  den.aspects.games.homeManager =
    { host, ... }:
    {
      imports = [ inputs.steam-config-nix.homeModules.default ];

      programs.steam.config = {
        enable = true;

        apps."2739990" = {
          name = "Mahjong Soul";
          # Unity otherwise snaps back to native 2880x1920 each launch ("Resolution Use Native" in its prefs).
          args = lib.optionals host.laptop [
            "-screen-width"
            "1920"
            "-screen-height"
            "1080"
            "-screen-fullscreen"
            "1"
            "-window-mode"
            "borderless"
          ];
        };
      };
    };
}
