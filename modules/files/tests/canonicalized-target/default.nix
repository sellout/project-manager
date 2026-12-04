{
  ## Targets are canonicalized, so paths derived from them (here, the
  ## `.gitattributes` entries) match the files.
  services.github.enable = true;
  project = {
    commit-by-default = true;
    file = {
      "./leading-dot".text = "";
      "doubled//slash".text = "";
      "inner/./dot".text = "";
    };
  };

  nmt.script = ''
    assertFileExists "project-files/leading-dot"
    assertFileExists "project-files/doubled/slash"
    assertFileExists "project-files/inner/dot"
    assertFileRegex "project-files/.gitattributes" '^/leading-dot linguist-generated$'
    assertFileRegex "project-files/.gitattributes" '^/doubled/slash linguist-generated$'
    assertFileRegex "project-files/.gitattributes" '^/inner/dot linguist-generated$'
  '';
}
