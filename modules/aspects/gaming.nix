{
  den.aspects.gaming = {
    nixos =
      {
        pkgs,
        lib,
        host,
        ...
      }:
      {
        # Cap Proton games (DXVK: D3D8-11, VKD3D: D3D12) at 60 fps on battery hosts; native Linux games are not covered.
        # Current DXVK ignores DXVK_FRAME_RATE (verified: 100 fps with it set), so use the config option instead.
        environment.sessionVariables = lib.mkIf host.laptop {
          DXVK_CONFIG = "dxvk.maxFrameRate=60";
          VKD3D_FRAME_RATE = "60";
        };

        environment.systemPackages = [
          (pkgs.heroic.override {
            extraPkgs = pkgs: [
              pkgs.gamescope
              pkgs.gamemode
            ];
          })
        ];

        programs = {
          steam = {
            enable = true;
            remotePlay.openFirewall = true;
            dedicatedServer.openFirewall = true;
            localNetworkGameTransfers.openFirewall = true;
          };

          gamemode.enable = true;
          gamescope.enable = true;
        };
      };
  };
}
