{ inputs, ... }:
{
  flake-file.inputs.nixflix = {
    url = "github:kiriwalawren/nixflix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  # Media stack migrated from barkstation's old Portainer stacks; state dirs copied from their /config volumes.
  # WARN: nixflix deletes anything undeclared on every start, so settings here are transcribed from the old DBs.
  den.aspects.media-server.nixos =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # Old *arr "import using script": hardlink from downloads into the library.
      forceHardlink = pkgs.writeShellScript "force-hardlink" ''
        mkdir -p "$(dirname "$2")"
        ln "$1" "$2"
      '';
      # Old containers ran as 1026:100, which owns the NAS media and Transmission's downloads.
      # fs.protected_hardlinks refuses hardlinking someone else's 0644 file, so Sonarr/Radarr run as vera.
      mediaOwner = {
        user = "vera";
        group = "users";
      };
    in
    {
      imports = [ inputs.nixflix.nixosModules.default ];

      # Old API keys are kept so existing clients (apps, Prowlarr sync, Seerr) keep working.
      age.secrets =
        lib.genAttrs
          [
            "jellyfin-api-key"
            "jellyfin-vera-password"
            "sonarr-api-key"
            "radarr-api-key"
            "prowlarr-api-key"
            "seerr-api-key"
          ]
          (name: {
            file = ../../secrets/${name}.age;
            mode = "0400";
          });

      nixflix = {
        enable = true;
        # Same paths the old containers saw (/data = MeowStation:/volume1/data), so DB paths stay valid.
        mediaDir = "/data/media";
        downloadsDir = "/data/downloads";
        globals.libraryOwner = mediaOwner;

        # Download clients (Transmission in Docker) are left as they are in the *arr DBs.
        downloadarr.enable = false;

        # Root folders default to mediaDirs (/data/media/{tv,movies}), matching the old ones.
        # Delay/release profiles, import lists and metadata consumers match the old DBs at nixflix defaults.
        sonarr = {
          enable = true;
          openFirewall = true;
          inherit (mediaOwner) user group;
          config = {
            apiKey._secret = config.age.secrets.sonarr-api-key.path;
            hostConfig = {
              bindAddress = "*";
              logLevel = "debug";
              # "********" is the Servarr API's keep-stored-password placeholder, so vera's login survives.
              username = "vera";
              password = "********";
            };
            mediaManagement = {
              createEmptySeriesFolders = true;
              deleteEmptyFolders = false;
              downloadPropersAndRepacks = "doNotPrefer";
              useScriptImport = true;
              scriptImportPath = toString forceHardlink;
            };
          };
        };
        radarr = {
          enable = true;
          openFirewall = true;
          inherit (mediaOwner) user group;
          config = {
            apiKey._secret = config.age.secrets.radarr-api-key.path;
            hostConfig = {
              bindAddress = "*";
              logLevel = "debug";
              # "********" is the Servarr API's keep-stored-password placeholder, so vera's login survives.
              username = "vera";
              password = "********";
              logSizeLimit = 4;
            };
            mediaManagement = {
              downloadPropersAndRepacks = "doNotPrefer";
              useScriptImport = true;
              scriptImportPath = toString forceHardlink;
            };
          };
        };
        prowlarr = {
          enable = true;
          openFirewall = true;
          config = {
            apiKey._secret = config.age.secrets.prowlarr-api-key.path;
            hostConfig = {
              bindAddress = "*";
              logLevel = "debug";
              # "********" is the Servarr API's keep-stored-password placeholder, so vera's login survives.
              username = "vera";
              password = "********";
            };
            # Existing indexers are updated in place (credentials kept); only these fields are pushed.
            # Applications default to the nixflix Sonarr/Radarr (Lidarr/Readarr/Listenarr links dropped on purpose).
            indexers = [
              {
                name = "The Pirate Bay";
                enable = true;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "YTS";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "kickasstorrents.ws";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "Bangumi Moe";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "Internet Archive";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "Isohunt2";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "Knaben";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "SubsPlease";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "Uindex";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "TorrentsCSV";
                enable = false;
                priority = 1;
                appProfileId = 3;
                tags = [ "all" ];
              }
              {
                name = "Darkpeers (API)";
                enable = true;
                priority = 20;
                appProfileId = 3;
              }
              {
                name = "Milkie";
                enable = true;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "3D Torrents";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "ZkTorrent";
                enable = true;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "zetorrents";
                enable = true;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "NorTorrent";
                enable = true;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "RuTracker.RU";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "UzTracker";
                enable = false;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "EBookBay";
                enable = true;
                priority = 25;
                appProfileId = 3;
              }
              {
                name = "Nyaa.si";
                enable = true;
                priority = 25;
                appProfileId = 3;
              }
            ];
            # FlareSolverr itself still runs in Docker.
            indexerProxies = [
              {
                name = "FlareSolverr";
                host = "http://127.0.0.1:8191/";
                requestTimeout = 60;
                tags = [ "flare" ];
              }
            ];
          };
        };

        seerr = {
          enable = true;
          openFirewall = true;
          apiKey._secret = config.age.secrets.seerr-api-key.path;
          jellyfin = {
            externalHostname = "https://jellyfin.vera.lgbt";
            # Old Seerr only had Movies and TV enabled.
            excludeLibraries = [
              "Music"
              "NSFW"
              "Pre-Roll"
            ];
          };
          # Same server names as before so existing requests keep their server.
          sonarr = lib.mkForce {
            sonarr = {
              apiKey._secret = config.age.secrets.sonarr-api-key.path;
              activeProfileName = "1080p";
              activeDirectory = "/data/media/tv";
              activeAnimeDirectory = "/data/media/tv";
              isDefault = true;
              syncEnabled = true;
            };
          };
          radarr = lib.mkForce {
            radarr = {
              apiKey._secret = config.age.secrets.radarr-api-key.path;
              activeProfileName = "HD Bluray + WEB";
              activeDirectory = "/data/media/movies";
              isDefault = true;
              syncEnabled = true;
            };
          };
          settings = {
            network.trustProxy = true;
            metadata = {
              tv = "tvdb";
              anime = "tvdb";
            };
          };
        };

        # nixflix overwrites all Jellyfin settings on every start.
        # Below is the old /config, keeping only values that differ from nixflix defaults.
        jellyfin = {
          enable = true;
          openFirewall = true;
          dataDir = "/config";
          configDir = "/config/config";
          logDir = "/config/log";
          cacheDir = "/cache";
          apiKey = {
            _secret = config.age.secrets.jellyfin-api-key.path;
          };
          # Existing admin; mutable (default) so nixflix never touches the migrated user.
          # The password is only used if the user is ever recreated; it is not vera's current one.
          users.vera = {
            policy.isAdministrator = true;
            password._secret = config.age.secrets.jellyfin-vera-password.path;
          };
          branding.splashscreenLocation = "";

          system = {
            metadataPath = "/config/metadata";
            cacheSize = 400;
            metadataOptions = [
              {
                itemType = "Book";
                disabledMetadataSavers = [ ];
                localMetadataReaderOrder = [ ];
                disabledMetadataFetchers = [ ];
                metadataFetcherOrder = [ ];
                disabledImageFetchers = [ ];
                imageFetcherOrder = [ ];
              }
              {
                itemType = "Movie";
                disabledMetadataSavers = [ ];
                localMetadataReaderOrder = [ ];
                disabledMetadataFetchers = [ ];
                metadataFetcherOrder = [ ];
                disabledImageFetchers = [ ];
                imageFetcherOrder = [ ];
              }
              {
                itemType = "MusicVideo";
                disabledMetadataSavers = [ ];
                localMetadataReaderOrder = [ ];
                disabledMetadataFetchers = [
                  "The Open Movie Database"
                ];
                metadataFetcherOrder = [ ];
                disabledImageFetchers = [
                  "The Open Movie Database"
                ];
                imageFetcherOrder = [ ];
              }
              {
                itemType = "Series";
                disabledMetadataSavers = [ ];
                localMetadataReaderOrder = [ ];
                disabledMetadataFetchers = [ ];
                metadataFetcherOrder = [ ];
                disabledImageFetchers = [ ];
                imageFetcherOrder = [ ];
              }
              {
                itemType = "MusicAlbum";
                disabledMetadataSavers = [ ];
                localMetadataReaderOrder = [ ];
                disabledMetadataFetchers = [
                  "TheAudioDB"
                ];
                metadataFetcherOrder = [ ];
                disabledImageFetchers = [ ];
                imageFetcherOrder = [ ];
              }
              {
                itemType = "MusicArtist";
                disabledMetadataSavers = [ ];
                localMetadataReaderOrder = [ ];
                disabledMetadataFetchers = [
                  "TheAudioDB"
                ];
                metadataFetcherOrder = [ ];
                disabledImageFetchers = [ ];
                imageFetcherOrder = [ ];
              }
              {
                itemType = "BoxSet";
                disabledMetadataSavers = [ ];
                localMetadataReaderOrder = [ ];
                disabledMetadataFetchers = [ ];
                metadataFetcherOrder = [ ];
                disabledImageFetchers = [ ];
                imageFetcherOrder = [ ];
              }
              {
                itemType = "Season";
                disabledMetadataSavers = [ ];
                localMetadataReaderOrder = [ ];
                disabledMetadataFetchers = [ ];
                metadataFetcherOrder = [ ];
                disabledImageFetchers = [ ];
                imageFetcherOrder = [ ];
              }
              {
                itemType = "Episode";
                disabledMetadataSavers = [ ];
                localMetadataReaderOrder = [ ];
                disabledMetadataFetchers = [ ];
                metadataFetcherOrder = [ ];
                disabledImageFetchers = [ ];
                imageFetcherOrder = [ ];
              }
            ];
            pluginRepositories = {
              "Jellyfin Stable" = {
                url = "https://repo.jellyfin.org/files/plugin/manifest.json";
                enabled = true;
                hash = "0mf5lr587shysk13z4c4qam0n12ic5zywxhifzp0h5yr6w6bplf1";
              };
              "last.fm" = {
                url = "https://jellyfin-repo.jesseward.com/manifest.json";
                enabled = true;
                hash = lib.fakeHash; # shortcut: host no longer resolves; only fetched if a plugin is declared from it
              };
              Enhanced = {
                url = "https://raw.githubusercontent.com/n00bcodr/jellyfin-plugins/main/10.11/manifest.json";
                enabled = true;
                hash = "1lfnqp3laq1vfwwa7qdf42mk5ddysy7bqkwf2l3krwyc14fjdkcg";
              };
              Paradox = {
                url = "https://www.iamparadox.dev/jellyfin/plugins/manifest.json";
                enabled = true;
                hash = "0jwrl1q9ldiw4m1xnsnxdir7mi49ncfpwmahwky6zihhb5rrpp11";
              };
              CherryFloors = {
                url = "https://raw.githubusercontent.com/CherryFloors/jellyfin-plugin-cinemamode/main/manifest.json";
                enabled = true;
                hash = "1825z0rckiwlp58kfzd6bxfc8jb1ilm91as3v1biz75zmwxfh1rb";
              };
            };
          };
          network = {
            localNetworkAddresses = [ ];
            publishedServerUriBySubnet = [
              "external=https://jellyfin.vera.lgbt"
            ];
          };
          encoding = {
            hardwareAccelerationType = "qsv";
            qsvDevice = "/dev/dri/renderD128";
            enableTonemapping = true;
            enableVppTonemapping = true;
            allowHevcEncoding = true;
            enableSubtitleExtraction = false;
            hardwareDecodingCodecs = [
              "h264"
              "hevc"
              "mpeg2video"
              "vc1"
              "vp8"
              "vp9"
              "av1"
            ];
          };
          branding = {
            loginDisclaimer = "Meowdy!";
            customCss = ''
              @import url("https://cdn.jsdelivr.net/gh/n00bcodr/jellyfish@main/10.11_fixes.css");
              @import url("https://cdn.jsdelivr.net/gh/n00bcodr/jellyfish@main/theme.css");
              @import url("https://cdn.jsdelivr.net/gh/n00bcodr/jellyfish@main/indicators.css");
              @import url("https://cdn.jsdelivr.net/gh/n00bcodr/jellyfish@main/progress_bar.css");
              @import url("https://cdn.jsdelivr.net/gh/n00bcodr/Jellyfish@main/ratings.css");
            '';
            splashscreenEnabled = true;
          };
          libraries = lib.mkForce {
            Movies = {
              collectionType = "movies";
              paths = [
                "/media/movies"
              ];
              enableRealtimeMonitor = true;
              enableChapterImageExtraction = false;
              extractChapterImagesDuringLibraryScan = false;
              enableTrickplayImageExtraction = false;
              extractTrickplayImagesDuringLibraryScan = false;
              saveLocalMetadata = false;
              enableAutomaticSeriesGrouping = false;
              enableEmbeddedTitles = false;
              enableEmbeddedExtrasTitles = false;
              enableEmbeddedEpisodeInfos = false;
              localMetadataReaderOrder = [
                "Nfo"
              ];
              skipSubtitlesIfEmbeddedSubtitlesPresent = false;
              customTagDelimiters = [
                "/"
                "|"
                ";"
                "\\"
              ];
              typeOptions = [
                {
                  type = "Movie";
                  metadataFetchers = [
                    "TheMovieDb"
                    "The Open Movie Database"
                  ];
                  metadataFetcherOrder = [
                    "TheMovieDb"
                    "The Open Movie Database"
                  ];
                  imageFetchers = [
                    "TheMovieDb"
                    "The Open Movie Database"
                    "Embedded Image Extractor"
                    "Screen Grabber"
                  ];
                  imageFetcherOrder = [
                    "TheMovieDb"
                    "The Open Movie Database"
                    "Embedded Image Extractor"
                    "Screen Grabber"
                  ];
                  imageOptions = [ ];
                }
              ];
            };
            Music = {
              collectionType = "music";
              paths = [
                "/media/beets"
              ];
              enableRealtimeMonitor = true;
              enableChapterImageExtraction = false;
              extractChapterImagesDuringLibraryScan = false;
              enableTrickplayImageExtraction = false;
              extractTrickplayImagesDuringLibraryScan = false;
              saveLocalMetadata = false;
              enableAutomaticSeriesGrouping = false;
              enableEmbeddedTitles = false;
              enableEmbeddedExtrasTitles = false;
              enableEmbeddedEpisodeInfos = false;
              localMetadataReaderOrder = [
                "Nfo"
              ];
              skipSubtitlesIfEmbeddedSubtitlesPresent = false;
              customTagDelimiters = [
                "/"
                "|"
                ";"
                "\\"
              ];
              typeOptions = [
                {
                  type = "MusicArtist";
                  metadataFetchers = [
                    "last.fm"
                    "Discogs"
                    "MusicBrainz"
                  ];
                  metadataFetcherOrder = [
                    "TheAudioDB"
                    "last.fm"
                    "Discogs"
                    "MusicBrainz"
                  ];
                  imageFetchers = [
                    "TheAudioDB"
                  ];
                  imageFetcherOrder = [
                    "TheAudioDB"
                  ];
                  imageOptions = [
                    {
                      type = "Primary";
                      limit = 1;
                      minWidth = 0;
                    }
                    {
                      type = "Art";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "BoxRear";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Banner";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Box";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Disc";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Logo";
                      limit = 1;
                      minWidth = 0;
                    }
                    {
                      type = "Menu";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Thumb";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Backdrop";
                      limit = 1;
                      minWidth = 1280;
                    }
                  ];
                }
                {
                  type = "MusicAlbum";
                  metadataFetchers = [
                    "MusicBrainz"
                    "last.fm"
                    "Discogs"
                  ];
                  metadataFetcherOrder = [
                    "MusicBrainz"
                    "TheAudioDB"
                    "last.fm"
                    "Discogs"
                  ];
                  imageFetchers = [ ];
                  imageFetcherOrder = [
                    "TheAudioDB"
                    "last.fm"
                  ];
                  imageOptions = [
                    {
                      type = "Primary";
                      limit = 1;
                      minWidth = 0;
                    }
                    {
                      type = "Art";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "BoxRear";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Banner";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Box";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Disc";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Logo";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Menu";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Thumb";
                      limit = 0;
                      minWidth = 0;
                    }
                    {
                      type = "Backdrop";
                      limit = 0;
                      minWidth = 1280;
                    }
                  ];
                }
                {
                  type = "Audio";
                  metadataFetchers = [ ];
                  metadataFetcherOrder = [ ];
                  imageFetchers = [
                    "Image Extractor"
                  ];
                  imageFetcherOrder = [
                    "Image Extractor"
                  ];
                  imageOptions = [ ];
                }
                {
                  type = "MusicVideo";
                  metadataFetchers = [ ];
                  metadataFetcherOrder = [ ];
                  imageFetchers = [
                    "Embedded Image Extractor"
                    "Screen Grabber"
                  ];
                  imageFetcherOrder = [
                    "Embedded Image Extractor"
                    "Screen Grabber"
                  ];
                  imageOptions = [ ];
                }
              ];
            };
            NSFW = {
              collectionType = "homevideos";
              paths = [
                "/media/home-media"
              ];
              enableRealtimeMonitor = true;
              enableChapterImageExtraction = false;
              extractChapterImagesDuringLibraryScan = false;
              enableTrickplayImageExtraction = false;
              extractTrickplayImagesDuringLibraryScan = false;
              saveLocalMetadata = false;
              enableAutomaticSeriesGrouping = false;
              enableEmbeddedExtrasTitles = false;
              enableEmbeddedEpisodeInfos = false;
              localMetadataReaderOrder = [
                "Nfo"
              ];
              skipSubtitlesIfEmbeddedSubtitlesPresent = false;
              customTagDelimiters = [
                "/"
                "|"
                ";"
                "\\"
              ];
              typeOptions = [
                {
                  type = "Video";
                  metadataFetchers = [ ];
                  metadataFetcherOrder = [ ];
                  imageFetchers = [
                    "Embedded Image Extractor"
                    "Screen Grabber"
                  ];
                  imageFetcherOrder = [
                    "Embedded Image Extractor"
                    "Screen Grabber"
                  ];
                  imageOptions = [ ];
                }
              ];
            };
            Pre-Roll = {
              collectionType = "movies";
              paths = [
                "/media/pre-roll"
              ];
              enableRealtimeMonitor = true;
              enableChapterImageExtraction = false;
              extractChapterImagesDuringLibraryScan = false;
              enableTrickplayImageExtraction = false;
              extractTrickplayImagesDuringLibraryScan = false;
              saveLocalMetadata = false;
              enableAutomaticSeriesGrouping = false;
              enableEmbeddedTitles = false;
              enableEmbeddedExtrasTitles = false;
              enableEmbeddedEpisodeInfos = false;
              localMetadataReaderOrder = [
                "Nfo"
              ];
              skipSubtitlesIfEmbeddedSubtitlesPresent = false;
              customTagDelimiters = [
                "/"
                "|"
                ";"
                "\\"
              ];
              typeOptions = [
                {
                  type = "Movie";
                  metadataFetchers = [
                    "TheMovieDb"
                    "The Open Movie Database"
                    "TheTVDB"
                  ];
                  metadataFetcherOrder = [
                    "TheMovieDb"
                    "The Open Movie Database"
                    "TheTVDB"
                  ];
                  imageFetchers = [
                    "TheMovieDb"
                    "TheTVDB"
                    "The Open Movie Database"
                    "Embedded Image Extractor"
                    "Screen Grabber"
                  ];
                  imageFetcherOrder = [
                    "TheMovieDb"
                    "TheTVDB"
                    "The Open Movie Database"
                    "Embedded Image Extractor"
                    "Screen Grabber"
                  ];
                  imageOptions = [ ];
                }
              ];
            };
            TV = {
              collectionType = "tvshows";
              paths = [
                "/media/tv"
              ];
              enableRealtimeMonitor = true;
              enableChapterImageExtraction = false;
              extractChapterImagesDuringLibraryScan = false;
              enableTrickplayImageExtraction = false;
              extractTrickplayImagesDuringLibraryScan = false;
              saveLocalMetadata = false;
              enableAutomaticSeriesGrouping = false;
              enableEmbeddedTitles = false;
              enableEmbeddedExtrasTitles = false;
              enableEmbeddedEpisodeInfos = false;
              localMetadataReaderOrder = [
                "Nfo"
              ];
              skipSubtitlesIfEmbeddedSubtitlesPresent = false;
              customTagDelimiters = [
                "/"
                "|"
                ";"
                "\\"
              ];
              typeOptions = [
                {
                  type = "Series";
                  metadataFetchers = [
                    "TheTVDB"
                  ];
                  metadataFetcherOrder = [
                    "TheTVDB"
                    "Missing Episode Fetcher"
                    "TheMovieDb"
                    "The Open Movie Database"
                  ];
                  imageFetchers = [
                    "TheTVDB"
                  ];
                  imageFetcherOrder = [
                    "TheTVDB"
                    "TheMovieDb"
                  ];
                  imageOptions = [ ];
                }
                {
                  type = "Season";
                  metadataFetchers = [
                    "TheTVDB"
                  ];
                  metadataFetcherOrder = [
                    "TheTVDB"
                    "TheMovieDb"
                  ];
                  imageFetchers = [
                    "TheTVDB"
                  ];
                  imageFetcherOrder = [
                    "TheTVDB"
                    "TheMovieDb"
                  ];
                  imageOptions = [ ];
                }
                {
                  type = "Episode";
                  metadataFetchers = [
                    "TheTVDB"
                  ];
                  metadataFetcherOrder = [
                    "TheTVDB"
                    "TheMovieDb"
                    "The Open Movie Database"
                  ];
                  imageFetchers = [
                    "TheTVDB"
                    "Embedded Image Extractor"
                    "Screen Grabber"
                  ];
                  imageFetcherOrder = [
                    "TheTVDB"
                    "Embedded Image Extractor"
                    "Screen Grabber"
                    "TheMovieDb"
                    "The Open Movie Database"
                  ];
                  imageOptions = [ ];
                }
              ];
            };
          };
        };
      };

      # NAS dirs already exist, and early-boot tmpfiles would block on the NFS automount.
      systemd.tmpfiles.settings = {
        "10-nixflix"."/data/downloads" = lib.mkForce { };
        "10-nixflix"."/data/media" = lib.mkForce { };
        "10-radarr"."/data/media/movies" = lib.mkForce { };
        "10-sonarr"."/data/media/tv" = lib.mkForce { };
      };
      # Jellyfin item IDs derive from paths, so it runs on the old container's /config, /cache and /media.
      # The data itself stays under /var/lib and /var/cache.
      fileSystems."/config" = {
        device = "/var/lib/jellyfin";
        fsType = "none";
        options = [ "bind" ];
      };
      fileSystems."/cache" = {
        device = "/var/cache/jellyfin";
        fsType = "none";
        options = [ "bind" ];
      };
      systemd.tmpfiles.rules = [ "d /media 0755 root root -" ];
      systemd.services.jellyfin.serviceConfig.BindReadOnlyPaths = [ "/data/media:/media" ];

      # nixflix declares its service user as a system user homed in its dataDir; vera stays a normal user.
      users.users.vera = {
        isSystemUser = lib.mkForce false;
        home = lib.mkForce "/home/vera";
        group = lib.mkForce "users";
      };

      # Intel N100 QSV for Jellyfin transcoding (old container got /dev/dri).
      hardware.graphics = {
        enable = true;
        extraPackages = with pkgs; [
          intel-media-driver
          vpl-gpu-rt
        ];
      };
      users.users.jellyfin.extraGroups = [
        "render"
        "video"
      ];

    };
}
