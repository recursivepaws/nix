{
  # Desktop aspects (niri, fonts, gtk, GUI apps) gate on host.desktop; servers set it false.
  # laptop marks battery-powered form factor, orthogonal to desktop (a laptop still has a GUI).
  den.schema.host =
    { lib, ... }:
    {
      options.desktop = lib.mkOption {
        type = lib.types.bool;
        default = true;
      };
      options.laptop = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
    };

  den.hosts.x86_64-linux = {
    hericium = {
      desktop = true;
      users = {
        vera = { };
        work = { };
      };
    };
    amanita = {
      desktop = true;
      users = {
        # vera = { };
        work = { };
      };
    };
    ampulex = {
      desktop = true;
      laptop = true;
      users = {
        vera = { };
        work = { };
      };
    };
    barkstation = {
      desktop = false;
      users.vera = { };
    };
  };
}
