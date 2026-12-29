let
  host-hericium = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHc1lBH+WMR9uqtNaCBxheZBtQv7py+Cn9+vNaU3hmfa";
  host-amanita = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICoapGrblG64f7BN9XrTHYTLBpbSN0IPPWClPsIMBreS";
  host-ampulex = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICyEygWmYB6EnkI//w4JuKr7jNGIJAlRLXTCRhDb17BB";
  host-barkstation = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGGdqON1H+S3pPRDEyqC9tWOVx0l0gsTcn0xSlLMh1Rf";
  age-yubikey-identity = "age1yubikey1qwtem02lwn7jpfwl5mu4jsrvty8xhv7s5vn005530apnhjpmx8r8sup2ve0";
  age-1p-identity = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIINY5xZYRlbxjdw4N47VADFRSU3EeSI3Yze97F8cWGLS";
  keys = [
    host-hericium
    host-amanita
    host-ampulex
    host-barkstation
    age-yubikey-identity
    age-1p-identity
  ];
in
{
  "github.token.age".publicKeys = keys;
  "agent-env.age".publicKeys = keys;
  "secrets.age".publicKeys = keys;
  "lastfm.age".publicKeys = keys;
  "cachix-token.age".publicKeys = keys;
  "google-oauth-client-work.age".publicKeys = keys;
  "google-oauth-client-vera.age".publicKeys = keys;
  "falcon-cid.age".publicKeys = keys;
  "harmonia-key.age".publicKeys = keys;
  "jellyfin-api-key.age".publicKeys = keys;
  "jellyfin-vera-password.age".publicKeys = keys;
  "sonarr-api-key.age".publicKeys = keys;
  "radarr-api-key.age".publicKeys = keys;
  "prowlarr-api-key.age".publicKeys = keys;
  "seerr-api-key.age".publicKeys = keys;
}
