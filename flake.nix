{
  description = "Brancaleone: a band of knights that reviews your code, through headless claude";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { self, nixpkgs }:
    let
      # ponytail: x86_64-linux only, like the other workshops; genAttrs over systems when needed.
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      # `claude` is not bundled: it is taken from PATH, with your own login.
      packages.${system}.default = pkgs.writeShellScriptBin "brancaleone" ''
        exec ${pkgs.python3}/bin/python3 ${self}/runtime/review.py "$@"
      '';

      checks.${system}.test = pkgs.runCommand "brancaleone-test" { } ''
        ${pkgs.python3}/bin/python3 ${self}/tests/test_review.py
        touch $out
      '';

      devShells.${system}.default = pkgs.mkShell { packages = [ pkgs.python3 ]; };

      formatter.${system} = pkgs.nixpkgs-fmt;
    };
}
