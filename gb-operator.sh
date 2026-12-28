#!/usr/bin/env bash
# GB Operator launcher for 240-MP
# Dumps the cartridge in an Epilogue GB Operator and plays it in RetroArch (mGBA for GBA, mGBA or Gambatte for Game Boy / Color).
# Quit RetroArch to return to 240-MP.
# https://github.com/positroncollider/240mp-gb-operator

DATA="$HOME/.local/share/240-MP/gb-operator"

# ---- Settings (override any of these in $DATA/settings.conf) ----------------
SAVE_MODE="pi"               # "pi": the Pi keeps its own save per game, the cart is never written
                             # "sync": load the cart's save each time and write it back when you quit
SAVES="$DATA/saves"          # games/, history/ and cart-backups/ are created inside
AUDIO_DRIVER="alsa"          # works on Pi OS Lite; try "" (RetroArch default) on a desktop install
AUDIO_DEVICE=""              # e.g. "default:CARD=Headphones" for the Pi's 3.5 mm jack; empty = RetroArch default
THROWBACK=""                 # path to the throwback tool; empty = find it
CORE=""                      # path to mgba_libretro.so; empty = find it
GB_EMULATOR="mgba"           # core for Game Boy / Game Boy Color games: "gambatte" or "mgba" (GBA always uses mGBA)
GB_CORE=""                   # path to gambatte_libretro.so; empty = find it
GBA_SHADER="yes"             # use the bundled GBA shader preset if its shaders are installed
GB_SHADER="yes"              # light sharp-bilinear softening for Game Boy / Color games
# -----------------------------------------------------------------------------
[ -r "$DATA/settings.conf" ] && . "$DATA/settings.conf"

LOG="$DATA/last-run.log"
fail() { printf '\n  %s\n  Log: %s\n' "$1" "$LOG"; echo "FAIL: $1" >> "$LOG"; exit 1; }

mkdir -p "$DATA" "$SAVES/games" "$SAVES/history" "$SAVES/cart-backups"
: > "$LOG"

[ -n "$THROWBACK" ] || THROWBACK="$(command -v throwback)"
for t in "$HOME/.local/bin/throwback" "$HOME/.throwback/throwback"; do [ -x "$THROWBACK" ] || THROWBACK="$t"; done
[ -x "$THROWBACK" ] || fail "throwback not found. Set THROWBACK in $DATA/settings.conf."
if [ -z "$CORE" ]; then
  for c in /usr/lib/*/libretro/mgba_libretro.so /usr/lib/libretro/mgba_libretro.so \
           "$HOME/.config/retroarch/cores/mgba_libretro.so"; do
    [ -r "$c" ] && CORE="$c" && break
  done
fi
[ -r "$CORE" ] || fail "mGBA core not found. Install it (sudo apt install libretro-mgba) or set CORE in settings.conf."
if [ -z "$GB_CORE" ]; then
  for c in /usr/lib/*/libretro/gambatte_libretro.so /usr/lib/libretro/gambatte_libretro.so \
           "$HOME/.config/retroarch/cores/gambatte_libretro.so"; do
    [ -r "$c" ] && GB_CORE="$c" && break
  done
fi
command -v retroarch >/dev/null || fail "RetroArch not found (sudo apt install retroarch)."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
TS="$(date +%Y%m%d-%H%M%S)"

printf '\n  Reading cartridge...\n'
"$THROWBACK" dump-rom "$WORK/cart.rom" >> "$LOG" 2>&1 || fail "No cartridge detected, or the ROM dump failed."

# GB/GBC headers have the Nintendo logo at 0x104 (first byte 0xCE); anything else is treated as GBA.
if [ "$(od -An -tx1 -j 260 -N 1 "$WORK/cart.rom" | tr -d ' \n')" = "ce" ]; then EXT=gbc; else EXT=gba; fi
mv "$WORK/cart.rom" "$WORK/cart.$EXT"

# Name this game's Pi save after its header title plus a short fingerprint of the ROM.
if [ "$EXT" = gbc ]; then TOFF=308; TLEN=16; else TOFF=160; TLEN=12; fi
TITLE="$(dd if="$WORK/cart.$EXT" bs=1 skip=$TOFF count=$TLEN 2>/dev/null | tr -c 'A-Za-z0-9' ' ' | tr -s ' ' | sed 's/^ //; s/ $//; s/ /_/g')"
KEY="${TITLE:-game}-$(sha1sum "$WORK/cart.$EXT" | cut -c1-8)"
PISAVE="$SAVES/games/$KEY.srm"
echo "Game: $KEY ($EXT), save mode: $SAVE_MODE" >> "$LOG"

mkdir -p "$WORK/saves"
read_cart_save() {   # copies the cart's save to $WORK/start.srm and to cart-backups/
  if "$THROWBACK" read-save "$WORK/cart.sav" >> "$LOG" 2>&1 && [ -s "$WORK/cart.sav" ]; then
    cp "$WORK/cart.sav" "$SAVES/cart-backups/$KEY-$TS.sav"
    cp "$WORK/cart.sav" "$WORK/start.srm"
  fi
}
if [ "$SAVE_MODE" = sync ]; then
  read_cart_save
elif [ -s "$PISAVE" ]; then
  cp "$PISAVE" "$WORK/start.srm"
  echo "Using the Pi's save: $PISAVE" >> "$LOG"
else
  read_cart_save      # first time on the Pi: start from a copy of the cart's save
  [ -s "$WORK/start.srm" ] && echo "First time: starting from the cart's save" >> "$LOG"
fi
[ -s "$WORK/start.srm" ] && cp "$WORK/start.srm" "$WORK/saves/cart.srm"

# Settings for this run, layered on top of $DATA/retroarch.cfg
{
  printf 'savefile_directory = "%s"\n' "$WORK/saves"
  printf 'rgui_config_directory = "%s"\n' "$DATA/config"
  printf 'savestate_directory = "%s"\n' "$DATA/states"
  printf 'system_directory = "%s"\n' "$DATA/system"
  printf 'screenshot_directory = "%s"\n' "$DATA/screenshots"
  printf 'input_remapping_directory = "%s"\n' "$DATA/config/remaps"
  printf 'joypad_autoconfig_dir = "%s"\n' "$DATA/autoconfig"
  [ -r "$DATA/themes/240mp.cfg" ] && printf 'rgui_menu_theme_preset = "%s"\n' "$DATA/themes/240mp.cfg"
  [ -n "$AUDIO_DRIVER" ] && printf 'audio_driver = "%s"\n' "$AUDIO_DRIVER"
  [ -n "$AUDIO_DEVICE" ] && printf 'audio_device = "%s"\n' "$AUDIO_DEVICE"
  [ "$EXT" = gba ] && [ -r "$DATA/gba.cfg" ] && cat "$DATA/gba.cfg"
  [ "$EXT" != gba ] && [ -r "$DATA/gb.cfg" ] && cat "$DATA/gb.cfg"
} > "$WORK/append.cfg"

RUNCORE="$CORE"
if [ "$EXT" != gba ] && [ "$GB_EMULATOR" = gambatte ]; then
  if [ -r "$GB_CORE" ]; then RUNCORE="$GB_CORE"; else echo "Gambatte core not found, using mGBA" >> "$LOG"; fi
fi
echo "Core: $RUNCORE" >> "$LOG"

SHADER_ARG=()
if [ "$EXT" = gba ] && [ "$GBA_SHADER" = yes ] && [ -r "$DATA/gba.glslp" ]; then
  SHADER_ARG=(--set-shader="$DATA/gba.glslp")
fi
if [ "$EXT" != gba ] && [ "$GB_SHADER" = yes ] && [ -r "$DATA/gb.glslp" ]; then
  SHADER_ARG=(--set-shader="$DATA/gb.glslp")
fi

retroarch -f -L "$RUNCORE" --config "$DATA/retroarch.cfg" --appendconfig "$WORK/append.cfg" \
  "${SHADER_ARG[@]}" "$WORK/cart.$EXT" >> "$LOG" 2>&1

# After quitting: keep the new save (and the previous one in history/).
NEW="$WORK/saves/cart.srm"
if [ -s "$NEW" ] && ! cmp -s "$NEW" "$WORK/start.srm" 2>/dev/null; then
  [ -s "$PISAVE" ] && cp "$PISAVE" "$SAVES/history/$KEY-$TS-before.srm"
  cp "$NEW" "$PISAVE"
  echo "Saved progress to $PISAVE" >> "$LOG"
  if [ "$SAVE_MODE" = sync ]; then
    if [ -s "$WORK/cart.sav" ] && [ "$(stat -c %s "$WORK/cart.sav")" = "$(stat -c %s "$NEW")" ]; then
      cp "$NEW" "$WORK/new.sav"
      if "$THROWBACK" write-save -y "$WORK/new.sav" >> "$LOG" 2>&1; then
        echo "Wrote the save back to the cartridge" >> "$LOG"
      else
        echo "write-save failed; the cart still has its old save" >> "$LOG"
      fi
    else
      echo "Save size doesn't match the cart's; NOT written to the cartridge" >> "$LOG"
    fi
  fi
fi
exit 0
