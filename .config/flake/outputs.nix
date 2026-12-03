{
  flake-schemas,
  flake-utils,
  flaky,
  nixpkgs,
  nixpkgs-22_11,
  nixpkgs-23_05,
  nixpkgs-23_11,
  nixpkgs-24_05,
  nixpkgs-24_11,
  nixpkgs-25_05,
  nixpkgs-25_11,
  nixpkgs-26_05,
  nixpkgs-unstable,
  self,
  systems,
  treefmt-nix,
}: let
  pname = "project-manager";

  supportedSystems = import systems;

  pkgsFor = system:
    nixpkgs.legacyPackages.${system}.appendOverlays [flaky.overlays.default];

  releaseInfo = import ../../release.nix;

  localPackages = pkgs: {
    "${pname}" = pkgs.callPackage ../../project-manager {
      inherit (releaseInfo) release;
    };
  };
in
  {
    schemas =
      flake-schemas.schemas
      // import ../../nix/schemas.nix {inherit flake-schemas;};

    templates = import ../../templates;

    lib = import ../../nix/lib {inherit flake-utils pkgsFor self treefmt-nix;};

    overlays = {
      default =
        nixpkgs.lib.composeExtensions
        flaky.overlays.default
        self.overlays.local;

      local = final: prev:
        {
          lib =
            prev.lib
            // {
              projectConfiguration = self.lib.configuration;
              defaultProjectConfiguration = self.lib.defaultConfiguration;
            };
        }
        // localPackages final;
    };

    ## All of the modules included in Project Manager. You generally don’t
    ## need to use this directly, as these modules are loaded by default.
    ##
    ## NB: Project Manager also loads some modules inherited from nixpkgs.
    ##     Those are not yet included in this set.
    projectModules = import ../../modules/modules.nix;

    homeConfigurations =
      builtins.listToAttrs
      (builtins.map
        (flaky.lib.homeConfigurations.example self
          [({pkgs, ...}: {home.packages = [pkgs.${pname}];})])
        supportedSystems);
  }
  // flake-utils.lib.eachSystem supportedSystems (system: let
    projectConfigurationsFor = pkgs:
      flaky.lib.projectConfigurations.nix {
        inherit pkgs self supportedSystems;
      };

    pkgs = pkgsFor system;
  in {
    apps.tests = flake-utils.lib.mkApp {
      drv = pkgs.writeShellScriptBin "tests" ''
        exec env PATH="${pkgs.fzf}/bin:$PATH" \
          ${nixpkgs.lib.getExe pkgs.python3} ${self}/testing/tests.py "$@"
      '';
    };

    packages = let
      docs = import ../../docs {
        inherit pkgs self;
        inherit (releaseInfo) release isReleaseBranch;
      };
    in
      builtins.mapAttrs (_: pkgs.checkedDrv) (localPackages pkgs)
      // {
        default = self.packages.${system}.${pname};
        docs-html = docs.manual.html;
        docs-json = docs.options.json;
        docs-manpages = docs.manPages;
      };

    projectConfigurations = projectConfigurationsFor pkgs;

    devShells =
      self.projectConfigurations.${system}.devShells
      // {default = flaky.lib.devShells.default system self [] "";};

    checks = let
      checksWith = nixpkgs: overlay:
      ## x86_64-darwin isn’t supported from Nixpkgs 26.11 on.
        if
          nixpkgs.lib.versionOlder nixpkgs.lib.trivial.release "26.11"
          || system != "x86_64-darwin"
        then
          nixpkgs.lib.mapAttrs'
          (name:
            nixpkgs.lib.nameValuePair
            (name
              + "-"
              ## TODO: Can’t have dots in output names unil garnix-io/issues#30
              ##       is fixed.
              + builtins.replaceStrings
              ["."]
              ["_"]
              nixpkgs.lib.trivial.release))
          (projectConfigurationsFor
            (nixpkgs.legacyPackages.${system}.appendOverlays [
              (_: _: {
                ## `gnome2` before Nixpkgs 26.05 violates
                ## `lint-short-path-literals`. We don’t need it, so we hide it.
                gnome2 = {};
                ## The style versions end up in the generated .vale.ini, which
                ## has to match across Nixpkgs versions. This also provides
                ## them before Nixpkgs 24.05, which has no `valeStyles`. Vale
                ## itself has to come along, since older Vales can’t parse the
                ## newer styles’ regular expressions.
                inherit (pkgs) vale valeStyles;
              })
              overlay
            ]))
          .checks
        else {};
      allChecks =
        self.projectConfigurations.${system}.checks
        // checksWith nixpkgs-22_11 (_: _: {})
        // checksWith nixpkgs-23_05 (final: prev: {
          haskellPackages = prev.haskellPackages.extend (hfinal: hprev:
            if final.stdenv.hostPlatform.system == "i686-linux"
            then {
              ## This is a dependency of ShellCheck. This patch is cobbled
              ## together from haskell-foundation/foundation#573.
              basement =
                final.haskell.lib.appendPatch hprev.basement
                (final.fetchpatch {
                  name = "basement-i686-ghc-9.4.patch";
                  url = "https://github.com/haskell-foundation/foundation/pull/573/commits/38be2c93acb6f459d24ed6c626981c35ccf44095.patch";
                  sha256 = "17kz8glfim29vyhj8idw8bdh3id5sl9zaq18zzih3schfvyjppj7";
                  stripLen = 1;
                  ## FIXME: This doesn’t seem to modify the patch, so it
                  ##        doesn’t actually work.
                  postFetch = ''
                    sed -i 's/+#if __GLASGOW_HASKELL__ >= 904/+#if __GLASGOW_HASKELL__ >= 902/g' "$out"
                  '';
                });
            }
            else {});
        })
        // checksWith nixpkgs-23_11 (final: prev: {
          haskellPackages = prev.haskellPackages.extend (hfinal: hprev:
            if final.stdenv.hostPlatform.system == "i686-linux"
            then {
              pandoc_3_1_9 = final.haskell.lib.dontCheck hprev.pandoc_3_1_9;
            }
            else {});
        })
        // checksWith nixpkgs-24_05 (final: prev: {
          haskellPackages = prev.haskellPackages.extend (hfinal: hprev:
            if final.stdenv.hostPlatform.system == "i686-linux"
            then {
              pandoc_3_1_9 = final.haskell.lib.dontCheck hprev.pandoc_3_1_9;
              unordered-containers =
                final.haskell.lib.dontCheck
                hprev.unordered-containers;
            }
            else {});
        })
        // checksWith nixpkgs-24_11 (_: _: {})
        // checksWith nixpkgs-25_05 (_: _: {})
        // checksWith nixpkgs-25_11 (_: _: {})
        // checksWith nixpkgs-26_05 (_: _: {})
        ## This is covered by the version used to build Project Manager
        # // checksWith nixpkgs-26_11 (_: _: {})
        // checksWith nixpkgs-unstable (_: _: {})
        ## TODO: Run tests against all support Nixpkgs versions.
        // {
          tests =
            (import ../../testing {
              inherit pkgs;
              pmPkgs = pkgs;
              ## These cost more than everything else combined. `nix run .#tests
              ## -- all` includes them.
              enableBig = false;
            })
            .build
            .all;
        };
    in
      removeAttrs allChecks (
        ## TODO: Because the basement override isn’t working.
        nixpkgs.lib.optional (system == "i686-linux") "formatter-23_05"
        ## These Vale binaries have no `LC_UUID` load command, so macOS’s dyld
        ## refuses to load them (on at least macOS 26).
        ++ nixpkgs.lib.optionals (nixpkgs.lib.hasSuffix "-darwin" system) [
          "vale-22_11"
          "vale-23_11"
        ]
      );

    formatter = self.projectConfigurations.${system}.formatter;
  })
