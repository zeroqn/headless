{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  autoAddDriverRunpath,
  makeWrapper,
  curl,
  git,
  xdg-utils,
  releaseAsset,
  runtimeDeps,
}:

stdenvNoCC.mkDerivation {
  pname = "elyterminal-bin";
  inherit (releaseAsset) version;

  src = fetchurl {
    inherit (releaseAsset) url hash;
  };

  dontConfigure = true;
  dontBuild = true;

  nativeBuildInputs = [
    autoPatchelfHook
    autoAddDriverRunpath
    makeWrapper
  ];

  buildInputs = map lib.getLib runtimeDeps;
  runtimeDependencies = map lib.getLib runtimeDeps;

  # The upstream tarball is flat: binary, entry, icon, man page and licenses at
  # the top of a single directory. Normalize it into a store layout.
  unpackPhase = ''
    runHook preUnpack
    mkdir source
    tar --extract --gzip --file "$src" --directory source --strip-components=1
    runHook postUnpack
  '';

  sourceRoot = "source";

  installPhase = ''
    runHook preInstall

    install -Dm755 elyterminal "$out/bin/elyterminal"
    install -Dm644 elyterminal.1.gz "$out/share/man/man1/elyterminal.1.gz"
    install -Dm644 com.zacharyzhang.elyterminal.desktop \
      "$out/share/applications/com.zacharyzhang.elyterminal.desktop"
    install -Dm644 com.zacharyzhang.elyterminal.svg \
      "$out/share/icons/hicolor/scalable/apps/com.zacharyzhang.elyterminal.svg"
    install -d "$out/share/doc/elyterminal"
    cp -a licenses/. "$out/share/doc/elyterminal/"

    # The upstream DEB depends on git, curl and xdg-utils: the Git and file
    # panels shell out to them, and opening links goes through xdg-open.
    wrapProgram "$out/bin/elyterminal" \
      --prefix PATH : ${
        lib.makeBinPath [
          curl
          git
          xdg-utils
        ]
      }

    runHook postInstall
  '';

  passthru = { inherit runtimeDeps; };

  meta = {
    description = "Prebuilt GPU-rendered terminal on GPUI and Ely";
    homepage = "https://github.com/${releaseAsset.owner}/${releaseAsset.repo}/releases/tag/${releaseAsset.tag}";
    license = lib.licenses.mit;
    mainProgram = "elyterminal";
    platforms = [ releaseAsset.system ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
