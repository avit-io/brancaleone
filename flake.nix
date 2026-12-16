{
  description = "Brancaleone: a band of knights that reviews your code, through headless claude";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  # The band as an object of concione: lib.object and concione-verb, with Sinopia beneath them.
  inputs.concione.url = "github:avit-io/concione";
  # The types of their words: the value objects every context says the same way.
  inputs.bardo.url = "github:avit-io/bardo";
  inputs.bardo.inputs.sinopia.follows = "concione/sinopia";

  outputs = { self, nixpkgs, concione, bardo }:
    let
      # ponytail: x86_64-linux only, like the other workshops; genAttrs over systems when needed.
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; overlays = [ self.overlays.default ]; };

      # The diff of a commit, judged by the band, in Lisp: what the verb review asks.
      reviewDiff = pkgs.writeShellApplication {
        name = "brancaleone-review-diff";
        runtimeInputs = [ pkgs.git pkgs.brancaleone pkgs.coreutils ];
        text = builtins.readFile ./verbs/review-diff;
      };

      # The band as an object of concione, built: bin/verb, and what it says of itself.  The
      # flake names no verb: `review' is in verbs/verbs.el, and what Nix says is where the
      # source is, and with what it runs.
      object = concione.lib.object pkgs (band // { programs = [ reviewDiff ]; });
      band = {
        inherit self;
        script = ./verbs/verbs.el;
        loadPath = [ bardo.lib.lisp ];
      };
    in
    {
      # For another flake: `nixpkgs.overlays = [ brancaleone.overlays.default ]` gives pkgs.brancaleone.
      # `claude` is not bundled: it is taken from PATH, with your own login.
      overlays.default = final: prev: {
        brancaleone = final.writeShellScriptBin "brancaleone" ''
          BRANCALEONE_EMACS=${final.emacs-nox}/bin/emacs exec ${self}/bin/brancaleone "$@"
        '';
      };

      packages.${system} = {
        default = pkgs.brancaleone;
        review-diff = reviewDiff;
        # What concione builds once for a commit, and then speaks to:
        # `nix run .#object -- review of=URL rev=REV base=BASE`, or from a catalog,
        # (brancaleone . "github:avit-io/brancaleone").
        inherit object;
      };

      # The default app is the command: it is not the object, and concione never asks it.
      apps.${system} = {
        default = {
          type = "app";
          program = "${pkgs.brancaleone}/bin/brancaleone";
          meta.description = "La masnada, come comando";
        };
      }
      # For a gateway of before, that asks an app for each verb; it goes when none is left.
      // concione.lib.verbs pkgs (band // { names = [ "review" ]; runtimeInputs = [ reviewDiff ]; });

      checks.${system} = {
        # What concione builds of the band is built here too.
        inherit object;

        # No warning is let through, the band without claude, and the command answers.
        test = pkgs.runCommand "brancaleone-test" { nativeBuildInputs = [ pkgs.emacs-nox ]; } ''
          export HOME=$TMPDIR
          cp -r ${self}/. . && chmod -R u+w .
          emacs --batch -Q -L lisp --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile lisp/brancaleone.el
          rm -f lisp/*.elc
          emacs --batch -Q -L lisp -l test/brancaleone-test.el -f ert-run-tests-batch-and-exit
          ${pkgs.brancaleone}/bin/brancaleone --help | grep -q masnada
          touch $out
        '';

        # The verb review without claude: its Lisp, and its way through git.
        verbs = pkgs.runCommand "brancaleone-test-verbs"
          { nativeBuildInputs = [ (concione.lib.emacs pkgs) pkgs.git pkgs.bash ]; } ''
          export HOME=$TMPDIR
          cp -r ${self}/. . && chmod -R u+w .
          emacs --batch -Q -L lisp -L ${bardo.lib.lisp} --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile verbs/verbs.el
          rm -f verbs/*.elc
          emacs --batch -Q -L lisp -L ${bardo.lib.lisp} -l test/verbs-test.el -f ert-run-tests-batch-and-exit
          emacs --batch -Q -l concione-verb -f concione-verb-check-batch verbs/verbs.el
          bash test/review-diff-test.sh verbs/review-diff
          touch $out
        '';
      };

      devShells.${system}.default = pkgs.mkShell { packages = [ pkgs.emacs-nox ]; };

      formatter.${system} = pkgs.nixpkgs-fmt;
    };
}
