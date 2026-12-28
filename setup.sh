#!/usr/bin/env bash
# One-step setup for GB Operator on a Pi that already runs 240-MP.
# Installs what's missing (RetroArch, the mGBA core, Throwback, the Gambatte core), then runs install.sh.
# Usage: ./setup.sh [--yes] [--no-gambatte] [--dry-run]
#   --yes          don't ask before installing
#   --no-gambatte  skip building the Gambatte core (Game Boy games then use mGBA)
#   --dry-run      show what would be done, change nothing
# Safe to re-run: anything already installed is skipped.
set -e
cd "$(dirname "$0")"

YES=0; GAMBATTE=1; DRY=0
for a in "$@"; do case "$a" in
  --yes|-y) YES=1;; --no-gambatte) GAMBATTE=0;; --dry-run) DRY=1;;
  *) echo "Unknown option: $a"; exit 1;;
esac; done

say() { printf '  %s\n' "$1"; }
LOGF="$HOME/gb-operator-setup.log"
STEP=0; STEPS=1
step() { STEP=$((STEP+1)); printf '\n[%s/%s] %s\n' "$STEP" "$STEPS" "$1"; }
failed() { echo; echo "  That step failed. The last lines of the log:"; tail -n 15 "$LOGF" | sed 's/^/    /'; echo "  Full log: $LOGF"; exit 1; }
run() { if [ "$DRY" = 1 ]; then printf '  [dry run] %s\n' "$*"; else "$@"; fi; }
have_core() { for c in /usr/lib/*/libretro/$1_libretro.so /usr/lib/libretro/$1_libretro.so "$HOME/.config/retroarch/cores/$1_libretro.so"; do [ -r "$c" ] && return 0; done; return 1; }
find_throwback() { command -v throwback >/dev/null 2>&1 || [ -x "$HOME/.local/bin/throwback" ] || [ -x "$HOME/.throwback/throwback" ]; }

[ -d "$HOME/.local/share/240-MP" ] || { echo "240-MP data folder not found at $HOME/.local/share/240-MP. Run 240-MP once first."; exit 1; }
command -v apt-get >/dev/null || { echo "This setup uses apt (Raspberry Pi OS / Debian). On another system, install the pieces listed in the README and run ./install.sh."; exit 1; }

APT=(); NEED_TB=0; NEED_GAM=0
command -v retroarch >/dev/null || APT+=(retroarch)
have_core mgba || APT+=(libretro-mgba)
find_throwback || NEED_TB=1
if [ "$GAMBATTE" = 1 ] && ! have_core gambatte; then
  NEED_GAM=1; command -v git >/dev/null || APT+=(git); command -v make >/dev/null && command -v g++ >/dev/null || APT+=(build-essential)
fi

echo "Checking what's already installed..."
if [ ${#APT[@]} -eq 0 ] && [ $NEED_TB = 0 ] && [ $NEED_GAM = 0 ]; then say "Everything is already installed."; else
  [ ${#APT[@]} -gt 0 ] && say "apt packages to install: ${APT[*]}"
  [ $NEED_TB = 1 ] && say "Throwback (from github.com/nathankellenicki/throwback)"
  [ $NEED_GAM = 1 ] && say "Gambatte core (built from source, takes a few minutes)"
  if [ "$YES" = 0 ] && [ "$DRY" = 0 ]; then
    printf 'Install these now? It will ask for your sudo password. [Y/n] '; read -r ans
    case "$ans" in n|N|no|NO) echo "Cancelled."; exit 1;; esac
  fi
fi

: > "$LOGF" 2>/dev/null || true
[ ${#APT[@]} -gt 0 ] && STEPS=$((STEPS+1)); [ $NEED_TB = 1 ] && STEPS=$((STEPS+1)); [ $NEED_GAM = 1 ] && STEPS=$((STEPS+1))
if [ ${#APT[@]} -gt 0 ]; then
  step "Installing ${APT[*]}"
  if [ "$DRY" = 1 ]; then say "[dry run] sudo apt-get install -y ${APT[*]}"; else
    sudo -v || exit 1
    say "Downloading and installing (this can take a few minutes)..."
    { sudo apt-get update && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "${APT[@]}"; } >> "$LOGF" 2>&1 || failed
    say "Done."
  fi
fi

if [ $NEED_TB = 1 ]; then
  step "Installing Throwback"
  if [ "$DRY" = 1 ]; then say "[dry run] install Throwback with its official install script"; else
    { curl -fsSL https://raw.githubusercontent.com/nathankellenicki/throwback/main/scripts/install.sh | sh; } >> "$LOGF" 2>&1 || failed
    say "Done."
  fi
fi

if [ $NEED_GAM = 1 ]; then
  # Debian's libretro-gambatte package is an old 2016 snapshot, so build the current core.
  # Put it next to the mGBA core, where RetroArch looks for cores.
  DEST=""
  for c in /usr/lib/*/libretro/mgba_libretro.so /usr/lib/libretro/mgba_libretro.so; do [ -r "$c" ] && DEST="$(dirname "$c")" && break; done
  [ -n "$DEST" ] || DEST="/usr/lib/$(gcc -dumpmachine 2>/dev/null)/libretro"
  step "Building the Gambatte core (a few minutes on a Pi 4)"
  if [ "$DRY" = 1 ]; then say "[dry run] build gambatte-libretro and copy gambatte_libretro.so to $DEST/"; else
    B="$(mktemp -d)"; trap 'rm -rf "$B"' EXIT
    say "Downloading the source..."
    git clone -q --depth 1 https://github.com/libretro/gambatte-libretro "$B/g" >> "$LOGF" 2>&1 || failed
    TOTAL="$(make -C "$B/g" -f Makefile.libretro -n 2>/dev/null | grep -c -- ' -c ')"; [ "$TOTAL" -gt 0 ] || TOTAL=1
    n=0
    { make -C "$B/g" -f Makefile.libretro -j"$(nproc)" 2>&1; echo "MAKE_STATUS $?"; } | while IFS= read -r line; do
      echo "$line" >> "$LOGF"
      case "$line" in *" -c "*) n=$((n+1)); [ $n -gt $TOTAL ] && n=$TOTAL;; "MAKE_STATUS "*) echo "${line#MAKE_STATUS }" > "$B/status";; esac
      pct=$((n*100/TOTAL)); bar=$((pct/5))
      printf '\r  Building [%-20s] %3s%%' "$(printf '%*s' "$bar" '' | tr ' ' '#')" "$pct"
    done
    echo
    [ "$(cat "$B/status" 2>/dev/null)" = 0 ] && [ -r "$B/g/gambatte_libretro.so" ] || failed
    sudo mkdir -p "$DEST" && sudo cp "$B/g/gambatte_libretro.so" "$DEST/" || failed
    say "Gambatte core installed in $DEST"
  fi
fi

echo
if [ "$DRY" = 1 ]; then echo "Dry run finished. Nothing was changed."; exit 0; fi
step "Setting up GB Operator"
./install.sh

echo
echo "Using a Bluetooth controller? Pair it once with bluetoothctl (steps are in the README under Controls)."
echo "USB controllers and keyboards work right away."
echo
echo "All set. Put a cart in the Operator, pick GB Operator in 240-MP, and have fun!"
