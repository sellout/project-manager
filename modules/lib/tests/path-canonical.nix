{lib, ...}: let
  inherit (lib.pm.path) routeFromDir subpath;

  paths = [
    "."
    "./"
    ".//."
    "foo"
    "./foo"
    "foo/"
    "foo//bar"
    "foo/./bar"
    "./foo/./bar/"
    ".github/renovate.json"
    "./.github//renovate.json"
    "foo/../bar"
    ".."
  ];

  ## The two properties that make `canonical` a canonical form: it’s idempotent,
  ## and it preserves the components of the path.
  violates = path: let
    canon = subpath.canonical path;
  in
    (subpath.canonical canon != canon)
    || subpath.components canon != subpath.components path;

  violations = lib.filter violates paths;

  table = map (p: "${p} → ${subpath.canonical p}") paths;
in {
  project.file."result.txt".text = ''
    ${lib.concatStringsSep "\n" table}
    violations:${lib.concatMapStrings (v: "\n • ${v}") violations}
    route: ${routeFromDir "a/b" "./c//d"}
    route: ${routeFromDir "." "./c"}
  '';

  nmt.script = ''
    assertFileContent project-files/result.txt ${builtins.toFile "expected" ''
      . → .
      ./ → .
      .//. → .
      foo → foo
      ./foo → foo
      foo/ → foo
      foo//bar → foo/bar
      foo/./bar → foo/bar
      ./foo/./bar/ → foo/bar
      .github/renovate.json → .github/renovate.json
      ./.github//renovate.json → .github/renovate.json
      foo/../bar → foo/../bar
      .. → ..
      violations:
      route: ../../c/d
      route: c
    ''}
  '';
}
