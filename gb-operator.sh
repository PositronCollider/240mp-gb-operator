#!/usr/bin/env bash
# GB Operator launcher for 240-MP
# Dumps the cartridge in an Epilogue GB Operator, backs up its save, and plays it
# in RetroArch (mGBA core). Quit RetroArch to return to 240-MP.
# https://github.com/Namssorg/240mp-gb-operator

DATA="$HOME/.local/share/240-MP/gb-operator"

# ---- Settings (override any of these in $DATA/settings.conf) ----------------
SAVES="$DATA/saves"          # backups/ and pending/ are created inside
WRITEBACK="no"               # "yes" writes changed saves back to the cartridge
AUDIO_DRIVER="alsa"          # works on Pi OS Lite; try "" (RetroArch default) on a desktop install
AUDIO_DEVICE=""              # e.g. "default:CARD=Headphones" for the Pi's 3.5 mm jack; empty = RetroArch default
THROWBACK=""                 # path to the throwback tool; empty = find it
CORE=""                      # path to mgba_libretro.so; empty = find it
GBA_SHADER="yes"             # use the bundled GBA shader preset if its shaders are installed
# -----------------------------------------------------------------------------
[ -r "$DATA/settings.conf" ] && . "$DATA/settings.conf"

LOG="$DATA/last-run.log"
fail() { printf '\n  %s\n  Log: %s\n' "$1" "$LOG"; echo "FAIL: $1" >> "$LOG"; exit 1; }

mkdir -p "$DATA" "$SAVES/backups" "$SAVES/pending"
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
command -v retroarch >/dev/null || fail "RetroArch not found (sudo apt install retroarch)."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
TS="$(date +%Y%m%d-%H%M%S)"

printf '\n  Reading cartridge...\n'
"$THROWBACK" dump-rom "$WORK/cart.rom" >> "$LOG" 2>&1 || fail "No cartridge detected, or the ROM dump failed."

# GB/GBC headers have the Nintendo logo at 0x104 (first byte 0xCE); anything else is treated as GBA.
if [ "$(od -An -tx1 -j 260 -N 1 "$WORK/cart.rom" | tr -d ' \n')" = "ce" ]; then EXT=gbc; else EXT=gba; fi
mv "$WORK/cart.rom" "$WORK/cart.$EXT"

mkdir -p "$WORK/saves"
HAVE_SAVE=0
if "$THROWBACK" read-save "$WORK/cart.sav" >> "$LOG" 2>&1 && [ -s "$WORK/cart.sav" ]; then
  HAVE_SAVE=1
  cp "$WORK/cart.sav" "$SAVES/backups/$TS.sav"      # untouched backup, every time
  cp "$WORK/cart.sav" "$WORK/saves/cart.srm"
fi

# Settings for this run, layered on top of $DATA/retroarch.cfg
{
  printf 'savefile_directory = "%s"\n' "$WORK/saves"
  printf 'rgui_config_directory = "%s"\n' "$DATA/config"
  printf 'savestate_directory = "%s"\n' "$DATA/states"
  printf 'system_directory = "%s"\n' "$DATA/system"
  printf 'screenshot_directory = "%s"\n' "$DATA/screenshots"
  printf 'input_remapping_directory = "%s"\n' "$DATA/config/remaps"
  printf 'joypad_autoconfig_dir = "%s"\n' "$DATA/autoconfig"
  [ -n "$AUDIO_DRIVER" ] && printf 'audio_driver = "%s"\n' "$AUDIO_DRIVER"
  [ -n "$AUDIO_DEVICE" ] && printf 'audio_device = "%s"\n' "$AUDIO_DEVICE"
  [ -r "$DATA/controls.cfg" ] && cat "$DATA/controls.cfg"
  [ "$EXT" = gba ] && [ -r "$DATA/gba.cfg" ] && cat "$DATA/gba.cfg"
  [ "$EXT" != gba ] && [ -r "$DATA/gb.cfg" ] && cat "$DATA/gb.cfg"
} > "$WORK/append.cfg"

SHADER_ARG=()
if [ "$EXT" = gba ] && [ "$GBA_SHADER" = yes ] && [ -r "$DATA/gba.glslp" ]; then
  SHADER_ARG=(--set-shader="$DATA/gba.glslp")
fi

retroarch -f -L "$CORE" --config "$DATA/retroarch.cfg" --appendconfig "$WORK/append.cfg" \
  "${SHADER_ARG[@]}" "$WORK/cart.$EXT" >> "$LOG" 2>&1

# After quitting: keep any changed save; write it to the cartridge only if enabled.
if [ "$HAVE_SAVE" = 1 ] && [ -s "$WORK/saves/cart.srm" ] && ! cmp -s "$WORK/cart.sav" "$WORK/saves/cart.srm"; then
  cp "$WORK/saves/cart.srm" "$SAVES/pending/$TS.srm"
  echo "Changed save kept in $SAVES/pending/$TS.srm" >> "$LOG"
  if [ "$WRITEBACK" = yes ]; then
    if [ "$(stat -c %s "$WORK/cart.sav")" = "$(stat -c %s "$WORK/saves/cart.srm")" ]; then
      cp "$WORK/saves/cart.srm" "$WORK/new.sav"
      "$THROWBACK" write-save -y "$WORK/new.sav" >> "$LOG" 2>&1 || echo "write-save failed" >> "$LOG"
    else
      echo "Save size changed; NOT written to the cartridge." >> "$LOG"
    fi
  fi
fi
exit 0
