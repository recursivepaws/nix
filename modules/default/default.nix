{
  lib,
  den,
  ...
}:
let
  stateVersion = "25.11";
in
{
  # enable hm by default
  den.schema.user.classes = lib.mkDefault [ "homeManager" ];

  # host<->user provides
  den.schema.user.includes = [ den._.mutual-provider ];

  # hosts accept their users' own nixos content (den #694)
  den.schema.host.includes = [ den.batteries.user-aspects ];

  # Default aspects
  den.default.includes = [
    (
      { host, ... }:
      {
        includes = lib.optionals host.desktop (
          with den.aspects;
          [
            music
            beets
            spotify
            niri
            noctalia
            obsidian
            file-manager
            terminal
            browser
            claude
            artcraft
            keyboard
            software-repos
            ollama
          ]
        );
      }
    )
  ];

  # Allow unfree packages
  den.default.nixos =
    { pkgs, host, ... }:
    {
      system.stateVersion = stateVersion;

      # Wipe /tmp on every boot so stale files can't accumulate.
      boot.tmp.cleanOnBoot = true;

      # /etc/nixos read/write for all users; d: default ACL makes new files
      # inherit it, so ownership stops mattering after user switches.
      systemd.tmpfiles.rules = [
        "A+ /etc/nixos - - - - g:users:rwX,d:g:users:rwX"
      ];

      # Shared across all hosts; host-specific boot.loader.grub settings live per-host.
      boot.loader.efi.canTouchEfiVariables = true;
      boot.loader.efi.efiSysMountPoint = "/boot";

      # Back up pre-existing dotfiles instead of aborting the whole
      # home-manager activation when one collides with a managed file.
      home-manager.backupFileExtension = "hm-backup";

      # Set your time zone.
      time.timeZone = "America/New_York";

      nix.settings.trusted-users = [
        "root"
        "@wheel"
      ];

      nix.settings.experimental-features = [
        "nix-command"
        "flakes"
        "recursive-nix"
      ];

      nix.gc = {
        automatic = true;
        dates = "weekly";
        # A missed weekly run fires at boot (persistent timer); the delay keeps it out of the login window.
        randomizedDelaySec = "45min";
        options = "--delete-older-than 30d";
      };
      nix.optimise.automatic = true;

      # Select internationalisation properties.
      i18n.defaultLocale = "en_US.UTF-8";

      nixpkgs.config.allowUnfree = true;

      # Essential system packages
      environment.systemPackages =
        with pkgs;
        [
          eza
          bat
          zoxide
          tree
          networkmanager
          unzip
          fzf
          ripgrep
          fd
          clang
          htop
          jq

          # Dev toolchain + media tools shared by all hosts
          gcc # TODO: fix nvim building without these (gcc, gnumake)
          gnumake
          cargo
          go
          uv
          python314
          mold
          sccache
          clang-tools
          delta
          gawk
          bc
          wget
          lm_sensors
          yasm
          nasm
        ]
        ++ lib.optionals host.desktop [
          wayland
          scrcpy
          xprop
          v4l-utils
          guvcview
          ffmpeg-full
          SDL2
          yt-dlp
        ];

      environment.sessionVariables = {
        NIXOS_OZONE_WL = "1";
        GTK_USE_PORTAL = "1";
      };
      environment.pathsToLink = [
        "/share/applications"
        "/share/xdg-desktop-portal"
        "/share/gtksourceview-4"
      ];

      services = {
        openssh = {
          enable = true;
          settings = {
            PermitRootLogin = "no";
            PasswordAuthentication = false;
            KbdInteractiveAuthentication = false;
          };
        };
        pipewire.enable = host.desktop;
      };

      # Prevent OOM freezes
      services.earlyoom = {
        enable = true;
        freeMemThreshold = 5;
        freeSwapThreshold = 10;
        enableNotifications = host.desktop;
      };

      # WARN: USB autosuspend can lag external input devices.
      powerManagement.powertop.enable = host.laptop;

      # Compressed swap in RAM
      zramSwap = {
        enable = true;
        algorithm = "zstd";
      };

      programs = {
        # Laptop fans run on the EC; coolercontrold would only poll sensors.
        coolercontrol.enable = host.desktop && !host.laptop;
        fzf.fuzzyCompletion = true;
        _1password.enable = true;
        _1password-gui = {
          enable = host.desktop;
          polkitPolicyOwners = builtins.attrNames host.users;
        };
        nix-ld.enable = true;
        lazygit.enable = true;
        localsend.enable = host.desktop;
        gnupg.agent = {
          enable = true;
          enableSSHSupport = true;
          pinentryPackage = if host.desktop then pkgs.pinentry-gnome3 else pkgs.pinentry-curses;
        };
        zsh = {
          enable = true;
          ohMyZsh = {
            enable = true;
            plugins = [
              "git"
              "fzf"
              "history"
            ];
          };
          # fzf-tab: fzf-driven completion menu (needs to load after oh-my-zsh's compinit)
          interactiveShellInit = lib.mkAfter ''
            source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
            zstyle ':completion:*' menu no
            zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color=always $realpath'
            zstyle ':fzf-tab:*' switch-group ',' '.'
          '';
        };
        starship.enable = true;
        dconf.enable = true;
      };

    };

  den.default.homeManager =
    {
      pkgs,
      config,
      host,
      ...
    }:
    {
      home.stateVersion = stateVersion;
      nixpkgs.config.allowUnfree = true;
      # gtk2 is deprecation-broken (removal before 27.05); ir-lv2 still needs it.
      nixpkgs.config.problems.handlers."gtk+".broken = "warn";

      xdg.configFile."nixpkgs/config.nix".text = "{ allowUnfree = true; }";

      # Bugfix for the overloaded pnpm not being able to find the right spot
      xdg.configFile."pnpm/config.yaml".text = ''
        storeDir: ${config.home.homeDirectory}/.local/share/pnpm/store
      '';

      home.file."${config.xdg.configHome}/starship.toml".source = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/EdenEast/nightfox.nvim/refs/heads/main/extra/carbonfox/starship.toml";
        hash = "sha256-NneOWmWRhL5sgP/qFSSeVhf41W+waiadwz+KXL7s04s=";
      };

      systemd.user.startServices = "sd-switch";

      programs = {
        home-manager.enable = true;
        zsh = {
          dotDir = config.home.homeDirectory;
          initContent = ''
            nixfmt-all() {
              ${pkgs.nixfmt-tree}/bin/treefmt --tree-root "''${1:-.}"
            }
          '';
        };
      };

      # Packages I consider essential for all users on all systems
      home.packages =
        with pkgs;
        lib.optionals host.desktop [
          eog
          foliate
          cameractrls
          cameractrls-gtk4
          wl-clipboard
          (wrapSudo baobab)
          resources
          gnome-disk-utility
          vlc
          (wrapSudo popsicle)
          (wrapSudo gparted)
          fastmail-desktop
        ];
    };
}
