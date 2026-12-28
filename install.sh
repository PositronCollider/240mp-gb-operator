#!/usr/bin/env bash
# Installs the GB Operator script for 240-MP.
# Usage: ./install.sh [--gb-core=gambatte|mgba]
#   Chooses the emulator for Game Boy / Game Boy Color games (GBA always uses mGBA).
#   Without the flag, Gambatte is used if its core is found (you are asked first when run at a terminal). Change it later with GB_EMULATOR in settings.conf.
# Safe to re-run: your settings.conf, picture changes, saves and saved controller profiles are kept.
set -e
cd "$(dirname "$0")"

APP_DATA="$HOME/.local/share/240-MP"
SCRIPTS="$APP_DATA/user_scripts"
DATA="$APP_DATA/gb-operator"
ok=1
GBCHOICE=""; GBCHOICE_SET=0
for a in "$@"; do case "$a" in --gb-core=gambatte|--gb-core=mgba) GBCHOICE="${a#--gb-core=}"; GBCHOICE_SET=1;; *) echo "Unknown option: $a"; exit 1;; esac; done
say() { printf '  %s\n' "$1"; }

echo "Checking requirements..."
if command -v retroarch >/dev/null; then say "RetroArch: found"; else say "RetroArch: MISSING  ->  sudo apt install retroarch"; ok=0; fi
CORE=""
for c in /usr/lib/*/libretro/mgba_libretro.so /usr/lib/libretro/mgba_libretro.so "$HOME/.config/retroarch/cores/mgba_libretro.so"; do
  [ -r "$c" ] && CORE="$c" && break
done
if [ -n "$CORE" ]; then say "mGBA core: $CORE"; else say "mGBA core: MISSING  ->  sudo apt install libretro-mgba"; ok=0; fi
GBC=""
for c in /usr/lib/*/libretro/gambatte_libretro.so /usr/lib/libretro/gambatte_libretro.so "$HOME/.config/retroarch/cores/gambatte_libretro.so"; do
  [ -r "$c" ] && GBC="$c" && break
done
if [ -n "$GBC" ]; then say "Gambatte core (optional): $GBC"; else say "Gambatte core (optional): not found  ->  sudo apt install libretro-gambatte"; fi
if [ -z "$GBCHOICE" ]; then
  GBCHOICE=mgba
  if [ -n "$GBC" ]; then
    GBCHOICE=gambatte
    if [ -t 0 ]; then
      printf '  Use Gambatte for Game Boy / Color games? It colorizes many games automatically. [Y/n] '
      read -r ans; GBCHOICE_SET=1; case "$ans" in n|N|no|NO) GBCHOICE=mgba;; esac
    fi
  fi
fi
if [ "$GBCHOICE" = gambatte ] && [ -z "$GBC" ]; then say "Gambatte was requested but its core is not installed  ->  sudo apt install libretro-gambatte"; ok=0; fi
TB="$(command -v throwback || true)"
for t in "$HOME/.local/bin/throwback" "$HOME/.throwback/throwback"; do [ -z "$TB" ] && [ -x "$t" ] && TB="$t"; done
if [ -n "$TB" ]; then say "throwback: $TB"; else say "throwback: MISSING  ->  curl -fsSL https://raw.githubusercontent.com/nathankellenicki/throwback/main/scripts/install.sh | sh"; ok=0; fi
[ -d "$APP_DATA" ] || { say "240-MP data folder not found at $APP_DATA. Is 240-MP installed?"; ok=0; }
[ "$ok" = 1 ] || { echo "Install the missing pieces, then run this again."; exit 1; }

echo "Installing..."
mkdir -p "$SCRIPTS" "$DATA/config/mGBA" "$DATA/config/Gambatte" "$DATA/system"
cp gb-operator.sh "$SCRIPTS/gb-operator.sh"; chmod +x "$SCRIPTS/gb-operator.sh"
[ -e "$SCRIPTS/gb-operator.txt" ] || cp gb-operator.txt "$SCRIPTS/gb-operator.txt"
cp config/retroarch.cfg "$DATA/retroarch.cfg"
for f in gb.cfg gba.cfg; do [ -e "$DATA/$f" ] || cp "config/$f" "$DATA/$f"; done
[ -e "$DATA/config/mGBA/mGBA.opt" ] || cp config/mGBA.opt "$DATA/config/mGBA/mGBA.opt"
[ -e "$DATA/config/Gambatte/Gambatte.opt" ] || cp config/Gambatte.opt "$DATA/config/Gambatte/Gambatte.opt"

if [ ! -e "$DATA/settings.conf" ]; then
  {
    echo "# GB Operator settings. See README. Lines starting with # are ignored."
    echo "SAVE_MODE=\"pi\"   # \"pi\" = the Pi keeps its own saves; \"sync\" = load from and write back to the cart"
    echo "GB_EMULATOR=\"$GBCHOICE\"   # core for Game Boy / Color games: \"gambatte\" or \"mgba\""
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

# RetroArch menu colors (240-MP blue)
mkdir -p "$DATA/themes"
cp config/themes/240mp.cfg "$DATA/themes/"
say "Menu theme: installed"

# Re-running with --gb-core= (or answering the question) updates an existing install too.
if [ -e "$DATA/settings.conf" ] && ! grep -q '^GB_EMULATOR=' "$DATA/settings.conf"; then
  echo "GB_EMULATOR=\"$GBCHOICE\"" >> "$DATA/settings.conf"
elif [ -n "$GBCHOICE" ] && [ "$GBCHOICE_SET" = 1 ]; then
  sed -i "s/^GB_EMULATOR=.*/GB_EMULATOR=\"$GBCHOICE\"/" "$DATA/settings.conf"
fi
say "Game Boy / Color core: $GBCHOICE"

echo "Done. In 240-MP: Settings > Scripts > Rescan Scripts, and make sure Scripts is Enabled."
