{ den, ... }:
{
  # Pulled in by claude.nix for the vera user; mcp-servers options, uvxFromHome and uvEnv come from there.
  # HACK: these need mcp versions nixpkgs lacks, so uvx rather than a store build.
  den.aspects.jobs = {
    homeManager =
      {
        pkgs,
        uvxFromHome,
        uvEnv,
        ...
      }:
      {
        mcp-servers.settings.servers = {
          # Disabled for now. Login session lives in ~/.linkedin-mcp; first tool call opens a login window.
          # linkedin = {
          #   command = "${uvxFromHome}";
          #   args = [
          #     "mcp-server-linkedin@4.28.0"
          #     # Patchright's downloaded Chromium is not built for NixOS; use the system Chrome.
          #     "--chrome-path"
          #     "${pkgs.google-chrome}/bin/google-chrome-stable"
          #   ];
          #   env = uvEnv;
          # };

          # Indeed, Glassdoor, ZipRecruiter, Google Jobs, LinkedIn (scraped; sites rate-limit).
          jobspy = {
            command = "${uvxFromHome}";
            args = [ "mcp-jobspy@1.4.1" ];
            env = uvEnv;
          };

          # Greenhouse, Lever, Ashby boards via their public job-board APIs.
          ats-jobs = {
            command = "${uvxFromHome}";
            args = [ "ats-jobs-mcp@1.2.0" ];
            env = uvEnv;
          };
        };
      };
  };
}
