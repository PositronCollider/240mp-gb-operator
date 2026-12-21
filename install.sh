#!/usr/bin/env bash
# Installs the GB Operator script for 240-MP.
# Usage: ./install.sh [--controls 8bitdo-micro-k-mode]
# Safe to re-run: your settings.conf, picture changes, saves and saved controller profiles are kept.
set -e
cd "$(dirname "$0")"

CONTROLS=""
[ "$1" = "--controls" ] && CONTROLS="$2"

APP_DATA="$HOME/.local/share/240-MP"
SCRIPTS="$APP_DATA/user_scripts"
DATA="$APP_DATA/gb-operator"
ok=1
say() { printf '  %s\n' "$1"; }

echo "Checking requirements..."
if command -v retroarch >/dev/null; then say "RetroArch: found"; else say "RetroArch: MISSING  ->  sudo apt install retroarch"; ok=0; fi
CORE=""
for c in /usr/lib/*/libretro/mgba_libretro.so /usr/lib/libretro/mgba_libretro.so "$HOME/.config/retroarch/cores/mgba_libretro.so"; do
  [ -r "$c" ] && CORE="$c" && break
done
if [ -n "$CORE" ]; then say "mGBA core: $CORE"; else say "mGBA core: MISSING  ->  sudo apt install libretro-mgba"; ok=0; fi
TB="$(command -v throwback || true)"
for t in "$HOME/.local/bin/throwback" "$HOME/.throwback/throwback"; do [ -z "$TB" ] && [ -x "$t" ] && TB="$t"; done
if [ -n "$TB" ]; then say "throwback: $TB"; else say "throwback: MISSING  ->  curl -fsSL https://raw.githubusercontent.com/nathankellenicki/throwback/main/scripts/install.sh | sh"; ok=0; fi
[ -d "$APP_DATA" ] || { say "240-MP data folder not found at $APP_DATA. Is 240-MP installed?"; ok=0; }
[ "$ok" = 1 ] || { echo "Install the missing pieces, then run this again."; exit 1; }

echo "Installing..."
mkdir -p "$SCRIPTS" "$DATA/config/mGBA" "$DATA/system"
cp gb-operator.sh "$SCRIPTS/gb-operator.sh"; chmod +x "$SCRIPTS/gb-operator.sh"
[ -e "$SCRIPTS/gb-operator.txt" ] || cp gb-operator.txt "$SCRIPTS/gb-operator.txt"
cp config/retroarch.cfg "$DATA/retroarch.cfg"
for f in gb.cfg gba.cfg; do [ -e "$DATA/$f" ] || cp "config/$f" "$DATA/$f"; done
[ -e "$DATA/config/mGBA/mGBA.opt" ] || cp config/mGBA.opt "$DATA/config/mGBA/mGBA.opt"

if [ ! -e "$DATA/settings.conf" ]; then
  {
    echo "# GB Operator settings. See README. Lines starting with # are ignored."
    echo "SAVE_MODE=\"pi\"   # \"pi\" = the Pi keeps its own saves; \"sync\" = load from and write back to the cart"
    echo "AUDIO_DRIVER=\"alsa\""
    if grep -qs '^[[:space:]]*enable_tvout=1' /boot/firmware/config.txt /boot/config.txt; then
      echo "AUDIO_DEVICE=\"default:CARD=Headphones\"   # composite output detected: sound through the 3.5 mm jack"
    else
      echo "AUDIO_DEVICE=\"\""
    fi
  } > "$DATA/settings.conf"
fi

# Controller profiles (RetroArch's joypad autoconfig collection, MIT), so common gamepads work.
mkdir -p "$DATA/autoconfig"
cp -R config/autoconfig/udev "$DATA/autoconfig/"   # adds/updates the bundled profiles, keeps any you saved
say "Controller profiles: installed"

# GBA shader: two public-domain libretro shaders, included in this package.
mkdir -p "$DATA/shaders"
cp config/shaders/*.glsl "$DATA/shaders/"
sed "s|@SHADER_DIR@|$DATA/shaders|g" config/gba.glslp.template > "$DATA/gba.glslp"
say "GBA shader: installed"

if [ -n "$CONTROLS" ]; then
  [ -r "config/controls/$CONTROLS.cfg" ] || { say "No controls file named $CONTROLS"; exit 1; }
  cp "config/controls/$CONTROLS.cfg" "$DATA/controls.cfg"
  say "Controls: $CONTROLS"
else
  [ -e "$DATA/controls.cfg" ] && say "Controls: keeping existing controls.cfg" || say "Controls: RetroArch defaults (keyboard and auto-configured gamepads)"
fi

echo "Done. In 240-MP: Settings > Scripts > Rescan Scripts, and make sure Scripts is Enabled."
