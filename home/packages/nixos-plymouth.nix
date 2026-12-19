# A Windows 95-style Nix OS Plymouth boot splash. A committed static background (clouds
# + the NixOS snowflake + "Nix OS" in W95FA + an empty Win95 progress track) plus a
# small script (NixOS95.script) that grows a solid navy fill inside the track. Drawing
# the background once (not cycling full-screen frames) avoids flicker. Reuses the
# password-dialog sprites from grassmunk's Chicago95 Plymouth theme, lifted from the
# same source as the SDDM theme and the cursors.
{ lib, runCommand, imagemagick, chicago95 }:

runCommand "nixos-plymouth" { nativeBuildInputs = [ imagemagick ]; } ''
  dst="$out/share/plymouth/themes/NixOS95"
  mkdir -p "$dst"
  src="${chicago95.src}/Plymouth/Chicago95"

  # static background + the script that animates the fill
  cp "${./nixos-boot-bg.png}" "$dst/background.png"
  cp "${./NixOS95.script}"     "$dst/NixOS95.script"
  # a solid navy fill bar (596x26 = the track interior; the script scales its width)
  magick -size 596x26 xc:'#000080' "$dst/progress_fill.png"

  # password-dialog sprites (reused) + a navy bullet (the source omits one)
  for a in box lock entry; do cp "$src/$a.png" "$dst/"; done
  magick -size 12x12 xc:none -fill '#000080' -draw "circle 6,6 6,1" "$dst/bullet.png"

  cat > "$dst/NixOS95.plymouth" <<EOF
[Plymouth Theme]
Name=Nix OS Boot Screen
Description=Windows 95-style Nix OS boot splash
ModuleName=script

[script]
ImageDir=/etc/plymouth/themes/NixOS95
ScriptFile=/etc/plymouth/themes/NixOS95/NixOS95.script
EOF
''
