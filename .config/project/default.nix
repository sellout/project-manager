### All available options for this file are listed in
### https://sellout.github.io/project-manager/options.xhtml
{
  config,
  flaky,
  lib,
  pkgs,
  self,
  supportedSystems,
  ...
}: let
  testedNixpkgsVersions = [
    "22_11"
    "23_05"
    "23_11"
    "24_05"
    "24_11"
    "25_05"
    "25_11"
    "26_05"
    "26_11" # tested, but covered by the Project Manager build
    "27_05"
  ];
in {
  imports = [
    ./github-pages.nix
  ];

  ## Ensure the template Nixpkgs matches the PM Nixpkgs, since
  ## `validate-template` overrides the inputs.
  assertions =
    lib.mapAttrsToList (name: template: let
      wanted = (import "${template.path}/flake.nix").inputs.nixpkgs.url;
      inherit (self.inputs.nixpkgs.lib.trivial) release;
    in {
      assertion = lib.hasSuffix "/release-${release}" wanted;
      message = "The ${name} template uses ${wanted}, but Project Manager uses Nixpkgs ${release}.";
    })
    self.templates;

  project = {
    name = "project-manager";
    summary = "Home Manager, but for repos.";
    license = "MIT"; # Induced by this being basically a fork of Home Manager

    ## Instantiate each template against this version of Project Manager, and
    ## check the result.
    checks = lib.mapAttrs' (name: _:
      lib.nameValuePair "${name}-template-validity"
      (flaky.pkgsLib.${pkgs.stdenv.hostPlatform.system}.checks.validate-template-with
        {
          overrideInputs = {
            inherit (self.inputs) flake-utils nixpkgs;
            "flake-utils/systems" = self.inputs.systems;
            project-manager = self;
          };
        }
        name
        self))
    self.templates;
  };

  ## development
  programs.git.ignoreRevs = [
    "85aa90127b474729fecedfbfce566c8db1760cd1" # formatting
  ];

  ## formatting
  programs = {
    shellcheck = {
      enable = true;
      ## We configure this one file specifically so that we test the ShellCheck
      ## check, rather than just relying on Treefmt all the time.
      includes = ["project-manager/project-manager"];
    };

    treefmt = {
      package = lib.mkForce pkgs.treefmt;
      ## Shell linter
      programs.shellcheck.enable = true;
      ## Shell formatter
      programs.shfmt.enable = true;
      settings = {
        formatter = let
          includes = ["project-manager/project-manager"];
        in {
          ## TODO: This one should be automatically excluded, not sure why it’s
          ##       causing `nix flake check` to fail.
          alejandra.excludes = ["nix-ci.nix"];
          prettier.excludes = [
            "modules/services/garnix/tests/default-features/garnix.yaml"
            "modules/services/garnix/tests/limited-features/garnix.yaml"
            "modules/services/github/tests/all-sections/settings.yml"
            "modules/services/github/tests/branch-protection/settings.yml"
            "modules/services/github/tests/paid-plan/settings.yml"
            "modules/services/github/tests/settings/settings.yml"
            "modules/services/renovate/tests/github-fork/renovate.json"
            "modules/services/renovate/tests/simple/renovate.json"
          ];
          shellcheck = {inherit includes;};
          shfmt = {inherit includes;};
        };
        ## TODO: This is overly broad. It captures the files that define the
        ##       tests as well as the golden files. Consider refining the tests’
        ##       filesystem structure to make it possible to capture only golden
        ##       files.
        ##
        ##       In the mean time, it can be helpful to comment out this line,
        ##       run `project-manager fmt` and then discard the formatting
        ##       applied to golden files (running the tests and seeing what
        ##       breaks should show you which files to revert).
        global.excludes = ["*/tests/*"];
      };
    };
    vale = {
      excludes = [
        "*.bash"
        "*.css"
        "*.py"
        "*.scss"
        "*.xml" # TODO: Remove this once we get the XSL transform working.
        "./docs/manual/manpage-urls.json"
        "./docs/project-manager.1"
        "./docs/project-configuration-nix-footer.5"
        "./docs/project-configuration-nix-header.5"
        "./project-manager/project-manager"
        "./project-manager/completion.fish"
        "./project-manager/completion.zsh"
        "./modules/programs/git/tests/repository-references/config"
        "./modules/programs/git/tests/settings/git/config"
        "./modules/programs/git/tests/settings/gitignore"
        ## Golden files for tests.
        "*/tests/*.json"
      ];
      vocab.${config.project.name}.accept = [
        "alejandra"
        "babelfish"
        "[Bb]oolean"
        "composable"
        "DBus"
        "dconf"
        "declutter"
        "decluttered"
        "decluttering"
        "devenv"
        "devShell"
        "Dhall"
        "formatters"
        "NixOS"
        "Nixpkgs"
        "NMT"
        "sandboxed"
        "subcommands"
        "systemd"
        "treefmt"
        "unsandboxed"
      ];
    };
  };

  ## publishing
  services.github.settings.repository.homepage = "https://sellout.github.io/${config.project.name}";
  services.github.settings.repository.private = false;
  services.github.settings.repository.topics = ["development" "nix-flakes"];
}
