{
  config,
  lib,
  ...
}: let
  cfg = config.services.renovate;
in {
  meta.maintainers = [lib.maintainers.sellout];

  options.services.renovate = {
    enable = lib.mkEnableOption "Renovate";

    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = {};
      description = ''
        Configuration written to {file}`renovate.json`. If GitHub is enabled and
        {var}`services.renovate.forkProcessing` _isn’t_ enabled, this is in
        {file}`$PROJECT_ROOT/.github/`, otherwise it’s in {file}`$PROJECT_ROOT/`
        directly. See <https://docs.renovatebot.com/> for documentation.
      '';
    };
  };

  config = lib.mkIf cfg.enable (let
    ## Renovate looks in multiple places for the configuration, so, when
    ## possible, we hide it in a directory that will already exist. But on a
    ## fork, Renovate only reads `forkProcessing` from a root `renovate.json`
    ## (https://docs.renovatebot.com/configuration-options/#forkprocessing).
    target =
      (
        if
          config.services.github.enable
          && cfg.settings.forkProcessing or null != "enabled"
        then ".github/"
        else ""
      )
      + "renovate.json";
  in {
    programs.vale.excludes = let
      file = config.project.file.${target};
    in
      lib.optional file.in-worktree "./${file.target}";

    project.file.${target}.text = lib.pm.generators.toJSON {} ({
        "$schema" = "https://docs.renovatebot.com/renovate-schema.json";
        extends = ["config:recommended"];
        nix.enabled = true;
      }
      // cfg.settings);
  });
}
