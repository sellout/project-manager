{lib}: let
  ## This isn't in Nixpkgs 23.05, but should be in the next release.
  subpath.components = path: let
    parts = builtins.split "/+(\\./+)*" path;
    partCount = lib.length parts / 2 + 1;
    skipStart =
      if lib.head parts == "."
      then 1
      else 0;
    skipEnd =
      if lib.last parts == "." || lib.last parts == ""
      then 1
      else 0;
    componentCount = partCount - skipEnd - skipStart;
  in
    if path == "."
    then []
    else
      lib.genList (
        index:
          lib.elemAt parts ((skipStart + index) * 2)
      )
      componentCount;

  ## The canonical spelling of a path: its components joined by single
  ## slashes, so
  ##
  ## - `./foo` and `foo/` → `foo`, and
  ## - `foo//bar` and `foo/./bar` → `foo/bar`.
  ##
  ## It’s idempotent, and preserves `subpath.components`. It doesn’t resolve
  ## `..`, since that isn’t sound in the presence of symlinks.
  ##
  ## The empty path (for example, `./`) canonicalizes to `.`. No implementation
  ## can make `"${canonical a}/${canonical b}"` canonical when either `a` or `b`
  ## is empty, so canonicalize after joining, not before.
  ##
  ## NOTE: Unlike Nixpkgs’ `lib.path.subpath.normalise`, this doesn’t add a
  ##       leading `./`, since paths derived from it (for example,
  ##       `.gitattributes` entries) need the minimal form to work from.
  subpath.canonical = path: let
    components = subpath.components path;
  in
    if components == []
    then "."
    else lib.concatStringsSep "/" components;

  ## TODO: This should strip the common prefix. Right now it always uses `../`
  ##       up to the top, then rebuilds the entire path. For example,
  ##       `route ./foo/bar/baz ./foo/bar/zab` is `../../../foo/bar/zab`, but it
  ##       could be `../zab`.
  routeFromComponents = components: destPath:
    subpath.canonical
    (lib.concatStringsSep "/" (map (_: "..") components ++ [destPath]));
in {
  inherit subpath;

  ## Find a path to `dest` from `source`. `source` must be a directory, not a
  ## file.
  routeFromDir = sourceDir:
    routeFromComponents (lib.pm.path.subpath.components sourceDir);

  ## Find a path to `dest` from the directory containing `source`. `source`
  ## must be a file, not a directory.
  routeFromFile = sourceFile:
    routeFromComponents (lib.init (lib.pm.path.subpath.components sourceFile));
}
