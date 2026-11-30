{ den, ... }:
let
  # 5000 is taken by the hightouch dev stack.
  port = 5100;
  # Always-on host that keeps every local build, for when the others are offline.
  hub = "barkstation";
  hubHostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGGdqON1H+S3pPRDEyqC9tWOVx0l0gsTcn0xSlLMh1Rf";
  # Host keys from the agenix recipients; each host's root pushes with its own.
  sshKeys =
    builtins.filter (k: builtins.substring 0 4 k == "ssh-")
      (import ../../secrets/secrets.nix)."harmonia-key.age".publicKeys;
in
{
  # Each host serves its store to tailnet peers, so nothing gets built twice.
  den.default.nixos =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      tailscale = lib.getExe config.services.tailscale.package;
      normalUsers = lib.attrNames (lib.filterAttrs (_: u: u.isNormalUser) config.users.users);
      isHub = config.networking.hostName == hub;
      syncDir = "/var/lib/nix-store-sync";
      # Any failure here would fail the build, so the hook always exits 0.
      queueHook = pkgs.writeShellApplication {
        name = "nix-store-sync-queue";
        runtimeInputs = [ pkgs.util-linux ];
        text = ''
          {
            flock 9
            tr ' ' '\n' <<<"''${OUT_PATHS:-}" >>${syncDir}/queue
          } 9>${syncDir}/lock || true
          exit 0
        '';
      };
      syncScript = pkgs.writeShellApplication {
        name = "nix-store-sync";
        runtimeInputs = [
          config.nix.package
          pkgs.openssh
          pkgs.util-linux
          pkgs.coreutils
        ];
        text = ''
          cd ${syncDir}
          # Lock only the rotation, so builds never wait on a slow copy.
          {
            flock 9
            if [ -e queue ]; then
              cat queue >>pending
              rm -f queue
            fi
          } 9>lock
          paths=(/run/current-system)
          if [ -e pending ]; then
            while IFS= read -r p; do
              # GC may have removed queued paths since they were built.
              if [ -e "$p" ]; then paths+=("$p"); fi
            done < <(sort -u pending)
          fi
          # The hub is untrusted and rejects unsigned local builds.
          nix store sign --key-file ${config.age.secrets.harmonia-key.path} -r "''${paths[@]}"
          # -s: the hub fetches public paths itself, sparing this uplink.
          nix copy -s --to 'ssh-ng://nix-ssh@${hub}?ssh-key=/etc/ssh/ssh_host_ed25519_key' "''${paths[@]}"
          # Reached only after a successful copy, so a failed run retries next hour.
          rm -f pending
        '';
      };
    in
    {
      # Untrusted, so pushes must carry the tailnet-cache signature.
      nix.sshServe = lib.mkIf isHub {
        enable = true;
        write = true;
        trusted = false;
        protocol = "ssh-ng";
        keys = sshKeys;
      };

      # Copied paths have no GC roots on the hub, so a normal GC would wipe the mirror every week.
      nix.gc.automatic = lib.mkIf isHub (lib.mkForce false);
      services.harmonia.gc = lib.mkIf isHub {
        enable = true;
        automatic = true;
        deleteOlderThan = "30d";
        # Only collect when the disk runs low, then spare anything pushed this week.
        ensureFree = "25%";
        keepRecent = "7d";
      };

      programs.ssh.knownHosts.${hub}.publicKey = hubHostKey;
      nix.settings.post-build-hook = lib.mkIf (!isHub) (lib.getExe queueHook);
      systemd.tmpfiles.rules = lib.mkIf (!isHub) [ "d ${syncDir} 0700 root root -" ];
      systemd.services.nix-store-sync = lib.mkIf (!isHub) {
        description = "Mirror locally built paths and the current system to ${hub}";
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        serviceConfig = {
          ExecStart = lib.getExe syncScript;
          Type = "oneshot";
          Nice = 19;
          IOSchedulingClass = "idle";
        };
        startAt = "hourly";
      };
      systemd.timers.nix-store-sync = lib.mkIf (!isHub) {
        timerConfig.Persistent = true;
      };

      # Join the personal tailnet once per host with `sudo tailscale up`.
      services.tailscale = {
        enable = true;
        openFirewall = true;
      };

      # Tailscale allows one operator, so the last login takes it for the noctalia widget.
      # Exact rule per user, so nobody can name someone else.
      security.sudo.extraRules = map (name: {
        users = [ name ];
        commands = [
          {
            command = "${tailscale} set --operator=${name}";
            options = [ "NOPASSWD" ];
          }
        ];
      }) normalUsers;
      systemd.user.services.tailscale-operator = {
        description = "Make the logged-in user the tailscale operator";
        wantedBy = [ "default.target" ];
        serviceConfig.Type = "oneshot";
        # Users without a sudo rule just fail here.
        serviceConfig.ExecStart = "/run/wrappers/bin/sudo -n ${tailscale} set --operator=%u";
      };

      age.secrets.harmonia-key.file = ../../secrets/harmonia-key.age;

      # Harmonia signs on request, so unsigned local builds are still accepted by peers.
      services.harmonia.cache = {
        enable = true;
        signKeyPaths = [ config.age.secrets.harmonia-key.path ];
        settings = {
          bind = "[::]:${toString port}";
          # Below cache.nixos.org's 40, so peers are asked first.
          priority = 30;
        };
      };
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ port ];

      nix.settings = {
        substituters = map (h: "http://${h}:${toString port}") (
          lib.remove config.networking.hostName (builtins.attrNames den.hosts.x86_64-linux)
        );
        trusted-public-keys = [ "tailnet-cache-1:2F9x91WEvGlKrfNW7ihzqOVLYUjjMhTI2Pzd+S7YmJc=" ];
        # An asleep peer must not stall every build.
        connect-timeout = 3;
        fallback = true;
      };
    };
}
