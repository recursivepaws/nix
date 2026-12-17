{ den, ... }:
{
  den.aspects.artcraft =
    {
      user ? null,
      ...
    }:
    {
      homeManager =
        {
          pkgs,
          lib,
          config,
          ...
        }:
        let
          home = config.home.homeDirectory;
          # Release AppImages, not nixpkgs: upstream ships several minor versions ahead of what Hydra builds.
          # Both AppImages share one layout: desktop file and icon at the root, icons under usr/share.
          craftApp =
            pname: version: hash:
            let
              src = pkgs.fetchurl {
                url = "https://github.com/storytold/${pname}/releases/download/v${version}/${pname}-${version}-linux-x86_64.AppImage";
                inherit hash;
              };
              contents = pkgs.appimageTools.extract { inherit pname version src; };
            in
            pkgs.appimageTools.wrapType2 {
              inherit pname version src;
              passthru = { inherit contents; };
              extraInstallCommands = ''
                install -Dm444 ${contents}/ai.storyteller.${pname}.desktop -t $out/share/applications
                cp -r ${contents}/usr/share/icons $out/share
              '';
            };
          photocraft = craftApp "photocraft" "0.24.6" "sha256-mXFV5sDu7IS5ABH10uQJQU1zC55i3BeyA/+xjty4mfo=";
          figcraft = craftApp "figcraft" "0.21.0" "sha256-y7pC5vkXPGjnbbv7weoI4L6XNhkbh2NTrjnpbg5EHic=";
          vectorcraft = craftApp "vectorcraft" "0.26.0" "sha256-kar6p41Xpb9p0kmYHmuyqzwOR5b+J4lFaUqyzfZJxVg=";
          # Vectorcraft's AppRun only launches the GUI, so MCP runs its bundled CLI in the same FHS env.
          vectorcraftCli = pkgs.buildFHSEnv (
            pkgs.appimageTools.defaultFhsEnvArgs
            // {
              name = "vectorcraft-cli";
              runScript = "${vectorcraft.contents}/usr/bin/vectorcraft-cli";
            }
          );
          # Headless MCP denies all file access unless each direction gets a root.
          automationRoots = [
            "--automation-read-root"
            home
            "--automation-write-root"
            "${home}/Pictures"
          ];
        in
        {
          home.packages = [
            photocraft
            figcraft
            vectorcraft
          ];
        }
        # optionalAttrs, not mkIf: mcp-servers options only exist when claude imports mcp-servers-nix.
        // lib.optionalAttrs (user != null && user.hasAspect den.aspects.claude) {
          # Each AppRun runs the bundled headless CLI instead of the app on its CLI flag.
          mcp-servers.settings.servers = {
            photocraft = {
              command = "${photocraft}/bin/photocraft";
              args = [
                "--cli"
                "mcp"
              ]
              ++ automationRoots;
            };
            figcraft = {
              command = "${figcraft}/bin/figcraft";
              args = [
                "cli"
                "mcp"
              ]
              ++ automationRoots;
            };
            vectorcraft = {
              command = "${vectorcraftCli}/bin/vectorcraft-cli";
              args = [ "mcp" ] ++ automationRoots;
            };
          };
        };
    };
}
