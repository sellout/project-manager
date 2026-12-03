{
  ## With GitHub enabled, the config is tucked into `.github/`.
  services = {
    github.enable = true;
    renovate.enable = true;
  };

  nmt.script = ''
    assertPathNotExists "project-files/renovate.json"
    assertFileExists "project-files/.github/renovate.json"
    assertFileContent "project-files/.github/renovate.json" ${../simple/renovate.json}
  '';
}
