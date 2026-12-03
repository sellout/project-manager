{
  ## Renovate only reads `forkProcessing` from a root config, so enabling it
  ## keeps the config out of `.github/`.
  services = {
    github.enable = true;
    renovate = {
      enable = true;
      settings.forkProcessing = "enabled";
    };
  };

  nmt.script = ''
    assertPathNotExists "project-files/.github/renovate.json"
    assertFileExists "project-files/renovate.json"
    assertFileContent "project-files/renovate.json" ${./renovate.json}
  '';
}
