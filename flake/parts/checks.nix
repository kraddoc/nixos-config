{ self, ... }:

{
  perSystem = _: {
    checks.nixos-irkalla = self.nixosConfigurations.irkalla.config.system.build.toplevel;
  };
}
