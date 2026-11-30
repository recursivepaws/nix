let
  # Personal cachix cache, pull only: pushes stopped in favour of syncing to barkstation (tailnet-cache.nix).
  cache = "recursivepaws";
  publicKey = "recursivepaws.cachix.org-1:TOIUVFStMLMVHRQxs0+Sv5qzJMNMOO0KdubeaDWGCVs=";
in
{
  den.default.nixos = {
    nix.settings.substituters = [ "https://${cache}.cachix.org" ];
    nix.settings.trusted-public-keys = [ publicKey ];
  };
}
