{
  den.default.homeManager =
    {
      pkgs,
      config,
      lib,
      host,
      ...
    }:
    let
      localDirs = [
        "Documents"
        "Downloads"
        "Pictures"
        "Pictures/Screenshots"
        "Music"
        "Videos"
        "Software"
      ];
    in
    lib.mkIf host.desktop {
      home.packages = with pkgs; [
        sassc
      ];

      # Ensure the existence of the local dirs used for bookmarks
      systemd.user.tmpfiles.rules = map (dir: "d %h/${dir} 0755 - - -") localDirs;

      gtk = {
        enable = true;
        theme = {
          name = "Nightfox-Dark-Carbonfox";
          # Dropped from nixpkgs over gtk-engine-murrine, which only the GTK2 variant needs.
          # Nothing here runs GTK2, so build upstream directly.
          package = pkgs.stdenvNoCC.mkDerivation {
            pname = "nightfox-gtk-theme";
            version = "0-unstable-2025-10-23";

            src = pkgs.fetchFromGitHub {
              owner = "Fausto-Korpsvart";
              repo = "Nightfox-GTK-Theme";
              rev = "f0212f2aa0d3d6cc0b313020d2d0122f313eafc9";
              hash = "sha256-KZR5vuMQnLa7AK77YB11BqgqwQHVVFfIe/rXzcocbwk=";
            };

            nativeBuildInputs = [ pkgs.sassc ];
            buildInputs = [ pkgs.gnome-themes-extra ];

            dontBuild = true;

            postPatch = ''
              patchShebangs themes/install.sh
            '';

            installPhase = ''
              runHook preInstall
              mkdir -p $out/share/themes
              cd themes
              ./install.sh -n Nightfox --tweaks carbonfox macos -d "$out/share/themes"
              runHook postInstall
            '';
          };
        };
        iconTheme = {
          name = "Papirus-Dark";
          package = pkgs.papirus-icon-theme;
        };
        gtk4.theme = config.gtk.theme;
        gtk4.extraConfig = {
          gtk-application-prefer-dark-theme = 1;
        };
        gtk3 = {
          bookmarks = (map (dir: "file://${config.home.homeDirectory}/${dir}") localDirs) ++ [
            "smb://vera@MeowStation.local/ MeowStation"
            "sftp://vera@barkstation.levkoy-chimera.ts.net/ BarkStation"
          ];
          extraConfig = {
            gtk-application-prefer-dark-theme = 1;
          };
        };
      };

      home.pointerCursor = {
        enable = true;
        gtk.enable = true;
        x11.enable = true;
        package = pkgs.bibata-cursors;
        name = "Bibata-Modern-Ice";
        size = 24;
      };

      dconf.settings = {
        "org/gnome/desktop/interface" = {
          color-scheme = "prefer-dark";
          # gtk-theme = "Nightfox-Dark-Carbonfox";
          # icon-theme = "Papirus-Dark";
          # cursor-theme = "Bibata-Modern-Ice";
          # cursor-size = 24;
        };
      };
    };
}
