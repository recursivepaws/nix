{ inputs, ... }:
let
  # Keep in sync with the computer-use-linux input tag below.
  version = "0.7.66";
in
{
  flake-file.inputs.computer-use-linux = {
    url = "github:agent-sh/computer-use-linux/v0.7.66";
    flake = false;
  };

  # Pulled in by claude.nix; mcp-servers options come from there.
  # Desktop control for Claude (screenshots, AT-SPI trees, mouse/keyboard) on Wayland/niri.
  den.aspects.computer-use = {
    nixos =
      { lib, host, ... }:
      lib.mkIf host.desktop {
        # Pointer input goes through /dev/uinput; semantic clicks need the a11y bus.
        hardware.uinput.enable = true;
        services.gnome.at-spi2-core.enable = true;
      };

    user.extraGroups = [ "uinput" ];

    homeManager =
      { pkgs, lib, ... }:
      let
        # Static musl release binaries, so no patchelf or nix-ld needed.
        # Hashes are the release's published .sha256 files.
        fetchBin =
          name: hash:
          pkgs.fetchurl {
            url = "https://github.com/agent-sh/computer-use-linux/releases/download/v${version}/${name}-x86_64-unknown-linux-musl";
            inherit hash;
          };
        computer-use-linux =
          pkgs.runCommand "computer-use-linux-${version}"
            {
              nativeBuildInputs = [ pkgs.makeWrapper ];
            }
            ''
              install -Dm755 ${fetchBin "computer-use-linux" "sha256-V3/NPu72OSaUKZ7n4kWoobglxhnZStOVZNKAyIFdV04="} $out/libexec/computer-use-linux
              install -Dm755 ${fetchBin "computer-use-linux-indicator" "sha256-kJntDtzZFxkCWp6gz/xk3Kxzo9iiIYLIc9gAaTLTzHU="} $out/libexec/computer-use-linux-indicator
              # The indicator resolves UI fonts by spawning fc-match.
              makeWrapper $out/libexec/computer-use-linux-indicator $out/bin/computer-use-linux-indicator \
                --prefix PATH : ${lib.makeBinPath [ pkgs.fontconfig ]}
              makeWrapper $out/libexec/computer-use-linux $out/bin/computer-use-linux \
                --set COMPUTER_USE_LINUX_INDICATOR_BIN $out/bin/computer-use-linux-indicator \
                --prefix PATH : ${
                  lib.makeBinPath [
                    pkgs.grim # screenshots via wlr-screencopy
                    pkgs.wtype # text input on wlroots-style compositors
                  ]
                }
            '';
      in
      {
        home.packages = [ computer-use-linux ];
        mcp-servers.settings.servers.computer-use-linux = {
          command = "${computer-use-linux}/bin/computer-use-linux";
          args = [ "mcp" ];
        };
        home.file.".claude/skills/computer-use-linux".source =
          "${inputs.computer-use-linux}/skills/computer-use-linux";
      };
  };
}
