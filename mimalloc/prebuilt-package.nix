{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  releaseAsset,
  runtimeDeps,
  pname ? "mimalloc-bin",
}:

stdenvNoCC.mkDerivation {
  inherit pname;
  inherit (releaseAsset) version;

  src = fetchurl {
    inherit (releaseAsset) url hash;
  };

  dontConfigure = true;
  dontBuild = true;

  nativeBuildInputs = [
    autoPatchelfHook
  ];

  buildInputs = map lib.getLib runtimeDeps;
  runtimeDependencies = map lib.getLib runtimeDeps;

  unpackPhase = ''
    runHook preUnpack
    mkdir source
    tar --extract --gzip --file "$src" --directory source
    runHook postUnpack
  '';

  sourceRoot = "source";

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -a . "$out"/
    chmod -R u+w "$out"

    # The archive merges the source build's out and dev outputs, but its
    # pkg-config and CMake files still name the builder's store paths.
    for pc in "$out"/lib/pkgconfig/*.pc; do
      [ -e "$pc" ] || continue
      old_out=$(sed -n 's/^prefix=//p' "$pc")
      old_dev=$(sed -n 's/^includedir=//p' "$pc")
      old_dev="''${old_dev%/include}"
      if [[ "$old_out" == /nix/store/* && "$old_dev" == /nix/store/* ]]; then
        files=("$pc")
        if [ -d "$out/lib/cmake" ]; then
          while IFS= read -r cmake; do
            files+=("$cmake")
          done < <(find "$out/lib/cmake" -type f -name '*.cmake')
        fi
        for file in "''${files[@]}"; do
          for old in "$old_out" "$old_dev"; do
            if grep -Fq "$old" "$file"; then
              substituteInPlace "$file" --replace-fail "$old" "$out"
            fi
          done
        done
      fi
    done
    rm -f "$out/nix-support/propagated-build-inputs"
    runHook postInstall
  '';

  meta = {
    description = "Prebuilt compact, fast, general-purpose memory allocator";
    homepage = "https://github.com/${releaseAsset.owner}/${releaseAsset.repo}/releases/tag/${releaseAsset.tag}";
    license = lib.licenses.bsd2;
    platforms = [ releaseAsset.system ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
