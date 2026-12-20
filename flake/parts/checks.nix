{ self, ... }:

{
  perSystem =
    { pkgs, ... }:
    let
      src = self.outPath;
    in
    {
      checks = {
        formatting =
          pkgs.runCommand "nix-formatting-check"
            {
              nativeBuildInputs = [ pkgs.nixfmt-tree ];
              inherit src;
            }
            ''
              export HOME="$TMPDIR"
              workdir="$TMPDIR/source"
              mkdir -p "$workdir"
              cp -R "$src"/. "$workdir"/
              chmod -R u+w "$workdir"
              cd "$workdir"
              treefmt --ci --tree-root "$workdir"
              touch "$out"
            '';

        statix =
          pkgs.runCommand "nix-statix-check"
            {
              nativeBuildInputs = [ pkgs.statix ];
              inherit src;
            }
            ''
              cd "$src"
              statix check
              touch "$out"
            '';

        deadnix =
          pkgs.runCommand "nix-deadnix-check"
            {
              nativeBuildInputs = [ pkgs.deadnix ];
              inherit src;
            }
            ''
              cd "$src"
              deadnix --fail .
              touch "$out"
            '';

        nixos-irkalla = self.nixosConfigurations.irkalla.config.system.build.toplevel;
      };
    };
}
