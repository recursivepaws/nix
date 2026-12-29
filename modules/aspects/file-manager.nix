{ den, ... }:
{
  den.aspects.file-manager = {
    homeManager =
      {
        lib,
        config,
        user,
        ...
      }:
      lib.mkMerge [
        (lib.optionalAttrs (user.hasAspect den.aspects.niri) {
          programs.niri.settings.binds."Mod+E".action = config.lib.niri.actions.spawn "nautilus";
        })
        {
          # Default is local-only + 50MB cap, so network/external drives and big videos get no thumbnail.
          dconf.settings."org/gnome/nautilus/preferences" = {
            show-image-thumbnails = "always";
            thumbnail-limit = lib.hm.gvariant.mkUint64 4096;
          };
        }
      ];

    nixos =
      { pkgs, lib, ... }:
      let
        # "image" "eog.desktop" [ "png" "jpeg" ] -> { "image/png" = "eog.desktop"; ... }
        assoc =
          prefix: app: subtypes:
          lib.genAttrs (map (t: "${prefix}/${t}") subtypes) (_: app);
      in
      {
        services.gvfs.enable = true;
        environment.systemPackages = with pkgs; [
          nautilus
          file-roller
          ffmpegthumbnailer # video thumbnails in nautilus
        ];
        xdg.mime.defaultApplications = lib.mergeAttrsList [
          {
            "inode/directory" = "org.gnome.Nautilus.desktop";
            "x-scheme-handler/opds" = "com.github.johnfactotum.Foliate.desktop";
          }
          (assoc "application" "com.github.johnfactotum.Foliate.desktop" [
            "pdf"
            "epub+zip"
            "x-mobipocket-ebook"
            "vnd.amazon.mobi8-ebook"
            "x-fictionbook+xml"
            "x-zip-compressed-fb2"
            "vnd.comicbook+zip"
          ])
          (assoc "image" "org.gnome.eog.desktop" [
            "png"
            "jpeg"
            "gif"
            "webp"
            "tiff"
            "bmp"
            "svg+xml"
            "heif"
            "avif"
          ])
          (assoc "video" "vlc.desktop" [
            "mp4"
            "mpeg"
            "webm"
            "quicktime"
            "x-matroska"
            "x-msvideo"
            "x-flv"
          ])
          (assoc "audio" "vlc.desktop" [
            "mpeg"
            "flac"
            "ogg"
            "x-wav"
            "x-m4a"
            "aac"
            "opus"
          ])
          (assoc "application" "org.gnome.FileRoller.desktop" [
            "zip"
            "x-tar"
            "gzip"
            "x-bzip2"
            "x-xz"
            "zstd"
            "x-7z-compressed"
            "vnd.rar"
          ])
        ];
      };
  };
}
