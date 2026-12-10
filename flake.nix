{
  description = "Brancaleone: a band of knights that reviews your code, through headless claude";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { self, nixpkgs }:
    let
      # ponytail: x86_64-linux only, like the other workshops; genAttrs over systems when needed.
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; overlays = [ self.overlays.default ]; };
    in
    {
      # For another flake: `nixpkgs.overlays = [ brancaleone.overlays.default ]` gives pkgs.brancaleone.
      # `claude` is not bundled: it is taken from PATH, with your own login.
      overlays.default = final: prev: {
        brancaleone = final.writeShellScriptBin "brancaleone" ''
          BRANCALEONE_EMACS=${final.emacs-nox}/bin/emacs exec ${self}/bin/brancaleone "$@"
        '';
      };

      packages.${system}.default = pkgs.brancaleone;

      # No warning is let through, the band without claude, and the command answers.
      checks.${system}.test = pkgs.runCommand "brancaleone-test" { nativeBuildInputs = [ pkgs.emacs-nox ]; } ''
        export HOME=$TMPDIR
        cp -r ${self}/. . && chmod -R u+w .
        emacs --batch -Q -L lisp --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile lisp/brancaleone.el
        rm -f lisp/*.elc
        emacs --batch -Q -L lisp -l test/brancaleone-test.el -f ert-run-tests-batch-and-exit
        ${pkgs.brancaleone}/bin/brancaleone --help | grep -q masnada
        touch $out
      '';

      devShells.${system}.default = pkgs.mkShell { packages = [ pkgs.emacs-nox ]; };

      formatter.${system} = pkgs.nixpkgs-fmt;
    };
}
