# Chicago95's cursor themes live in the upstream source but are NOT in the
# pkgs.chicago95 output (it packages only the GTK/icon theme). We lift the
# standard cursor set out of the *same* source, so there's no second fetch.
{ lib, stdenvNoCC, chicago95 }:

stdenvNoCC.mkDerivation {
  pname = "chicago95-cursors";
  inherit (chicago95) version src;

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    dst="$out/share/icons/Chicago95 Standard Cursors"
    install -d "$dst"
    # Only the real cursor-theme parts — skip the upstream build/ source dir.
    cp -r "Cursors/Chicago95 Standard Cursors/cursors" "$dst/cursors"
    cp "Cursors/Chicago95 Standard Cursors/index.theme" "$dst/index.theme"
    # Upstream ships no Inherits=, so apps get no fallback for cursor roles
    # Chicago95 lacks. Add a sane base theme to inherit from.
    echo "Inherits=Adwaita" >> "$dst/index.theme"
    runHook postInstall
  '';

  meta = {
    description = "Chicago95 Standard Cursors (lifted from the Chicago95 source)";
    homepage = "https://github.com/grassmunk/Chicago95";
    license = with lib.licenses; [ gpl3Plus mit ];
    platforms = lib.platforms.all;
  };
}
