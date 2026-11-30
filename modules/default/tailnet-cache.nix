{ den, ... }:
let
  # 5000 is taken by the hightouch dev stack.
  port = 5100;
in
{
  # Each host serves its store to tailnet peers, so nothing gets built twice.
  den.default.nixos =
    { config, lib, ... }:
    let
      tailscale = lib.getExe config.services.tailscale.package;
      normalUsers = lib.attrNames (lib.filterAttrs (_: u: u.isNormalUser) config.users.users);
    in
    {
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
