_:

{
  perSystem = { pkgs, ... }: {
    formatter = pkgs.nixfmt-tree;

    devShells.default = pkgs.mkShell {
      packages = with pkgs; [
        deadnix
        nixfmt-tree
        statix
        sops
        age
      ];
    };
  };
}
