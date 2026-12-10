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
          exec ${final.python3}/bin/python3 ${self}/runtime/review.py "$@"
        '';
      };

      packages.${system}.default = pkgs.brancaleone;

      checks.${system}.test = pkgs.runCommand "brancaleone-test" { } ''
        ${pkgs.python3}/bin/python3 ${self}/tests/test_review.py
        ${pkgs.brancaleone}/bin/brancaleone --help > /dev/null
        touch $out
      '';

      devShells.${system}.default = pkgs.mkShell { packages = [ pkgs.python3 ]; };

      formatter.${system} = pkgs.nixpkgs-fmt;
    };
}
