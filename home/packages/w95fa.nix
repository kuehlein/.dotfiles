# W95FA — a libre (SIL OFL-1.1) recreation of the Windows 95 UI font.
#
# Fontsource ships this only as webfonts (woff/woff2); desktop/GTK want a plain
# sfnt, so we strip the WOFF wrapper back to the underlying OTF (the font is CFF).
# Pinned to the immutable npm tarball (jsdelivr's CDN is the usual route but is
# not reachable from the build sandbox; the registry tarball is).
{ lib, stdenvNoCC, fetchzip, python3 }:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "w95fa";
  version = "5.3.0"; # @fontsource/win95fa

  src = fetchzip {
    url = "https://registry.npmjs.org/@fontsource/win95fa/-/win95fa-${finalAttrs.version}.tgz";
    hash = "sha256-FD+ggtH6wsXaB5jg/JqQAV3DLqkX09Z66QGbhJOsewQ=";
  };

  nativeBuildInputs = [ (python3.withPackages (ps: [ ps.fonttools ])) ];

  buildPhase = ''
    runHook preBuild
    python3 -c 'import sys; from fontTools.ttLib import TTFont; f = TTFont(sys.argv[1]); f.flavor = None; f.save(sys.argv[2])' \
      files/win95fa-latin-400-normal.woff W95FA.otf
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 W95FA.otf -t $out/share/fonts/opentype
    runHook postInstall
  '';

  meta = {
    description = "W95FA — libre recreation of the Windows 95 UI font";
    homepage = "https://fontsource.org/fonts/win95fa";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
})
