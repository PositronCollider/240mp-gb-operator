# GB Operator for 240-MP

I wanted to play my actual Game Boy carts on my CRT through [240-MP](https://github.com/anthonycaccese/240-MP), so I made this. Put a cart in your [Epilogue GB Operator](https://www.epilogue.co/), pick **GB Operator** from 240-MP's main menu, and the game starts in RetroArch. Quit RetroArch and you're back in 240-MP.

https://github.com/user-attachments/assets/a9953e18-d486-4e82-92ff-711b67a820b4

- Plays Game Boy (and should play Game Boy Color and GBA) carts straight from the Operator, with no ROM files to manage.
- Keeps your progress on the Pi, with an optional mode that syncs saves back to the cart.
- Works with a keyboard or remote, and most USB or Bluetooth gamepads.
- Comes with picture settings tuned for a CRT.

It's a takeover script for 240-MP's [Scripts module](https://github.com/anthonycaccese/240-MP/wiki/Module%3A-Scripts), so you need 240-MP already running on your TV. Its wiki covers that part.

**Already have 240-MP set up?** Jump to [Quick install](#quick-install-easiest-if-240-mp-is-already-set-up).

My setup: Raspberry Pi 4 running Raspberry Pi OS Lite (64-bit), composite out to a Sony KV-1380R, GB Operator on USB.

## Install

Everything here runs on the Pi. 240-MP takes over the screen, so the easiest way is to SSH in from another computer (turn SSH on when you set up the SD card in Raspberry Pi Imager).

### Quick install (easiest, if 240-MP is already set up)

> [!TIP]
> **Recommended.** This installs everything that's missing and sets up the script:
>
> ```
> sudo apt install -y git
> git clone https://github.com/positroncollider/240mp-gb-operator.git
> cd 240mp-gb-operator
> ./setup.sh
> ```
>
> It shows what it's going to install and asks first (`--dry-run` just shows the list). Safe to re-run.

Then in 240-MP, go to **Settings > Scripts > Rescan Scripts** and make sure **Scripts > Enabled** is on. **GB Operator** should show up on the main menu.

The script lives in `~/.local/share/240-MP/user_scripts/` and everything else (settings, saves, log) is in `~/.local/share/240-MP/gb-operator/`. To update, run `git pull` in the repo folder and `./setup.sh` again (it only installs what's missing). Your settings and saves are kept.

<details>
<summary><b>Manual install (click to expand)</b></summary>

For doing it yourself, or if you're not on a system with `apt`. You need:

- An Epilogue GB Operator plugged into the Pi over USB.
- [Throwback](https://github.com/nathankellenicki/throwback), a command line tool for the GB Operator by Nathan Kellenicki (an independent project, not from Epilogue). I'm on 2.1.0:
  ```
  curl -fsSL https://raw.githubusercontent.com/nathankellenicki/throwback/main/scripts/install.sh | sh
  ```
- RetroArch and the mGBA core (I'm on RetroArch 1.20.0 and mGBA 0.10.5):
  ```
  sudo apt install retroarch libretro-mgba
  ```
- The Gambatte core, which plays Game Boy and Game Boy Color games (mGBA handles GBA). Raspberry Pi OS's `libretro-gambatte` package is an old 2016 snapshot, so I build the current one. It takes a few minutes on a Pi 4:
  ```
  sudo apt install build-essential git
  git clone --depth 1 https://github.com/libretro/gambatte-libretro ~/gambatte-libretro
  cd ~/gambatte-libretro && make -f Makefile.libretro -j4
  sudo cp gambatte_libretro.so /usr/lib/aarch64-linux-gnu/libretro/
  ```
  Gambatte is optional. Without it, Game Boy games run on mGBA.

No BIOS file needed. Then:

```
git clone https://github.com/positroncollider/240mp-gb-operator.git
cd 240mp-gb-operator
./install.sh
```

The installer tells you what's missing if you skipped something. Then turn it on in 240-MP as above.

</details>

## How it works

1. It uses [Throwback](https://github.com/nathankellenicki/throwback) to dump the cart to a temp folder.
2. It checks the cart header to tell Game Boy / Game Boy Color from GBA.
3. It loads your save (see Saves).
4. It starts RetroArch with its own settings, so your normal RetroArch setup isn't touched. Gambatte plays Game Boy and Game Boy Color, mGBA plays GBA.
5. When you quit, your progress is saved on the Pi. Nothing is written back to the cart unless you turn that on.

A cart takes about 5 seconds to boot, or about 10 when it also has to read the cart's save (the first time you play a game, and every time in sync mode).

## Controls

**To get back to 240-MP:** press Start + Select on a gamepad, Esc twice on a keyboard, or choose **Quit RetroArch** in the RetroArch menu.

I've tested with:

- An [Air Mouse Remote MX3 Pro](https://www.amazon.com/dp/B0FGJ9YFH9) (the 2.4 GHz kind with a USB dongle), using its keyboard.
- An [8BitDo Micro](https://www.8bitdo.com/micro/) in D (gamepad) mode over Bluetooth.
- An Xbox Wireless Controller plugged into the Pi with a USB cable.

Other gamepads should work too, but I haven't tried any. USB pads work as soon as you plug them in. Bluetooth pads need to be paired once first.

**Keyboard:** RetroArch's standard keys. Arrow keys for the D-pad, X is A, Z is B, Enter is Start, Right Shift is Select, F1 opens the RetroArch menu, and Esc quits back to 240-MP (press it twice, RetroArch asks you to confirm).

**8BitDo Micro:** put the switch on the bottom in **D** mode and pair it over Bluetooth. **Start + Select** quits back to 240-MP, and the **Heart** button opens the RetroArch menu. The included profile has a small fix so its D-pad works over Bluetooth.

**Xbox controller:** **Start + Select** quits here too, and the Xbox button opens the RetroArch menu.

**Other gamepads:** the package includes RetroArch's [controller profiles](https://github.com/libretro/retroarch-joypad-autoconfig), so a lot of pads are set up automatically. If yours doesn't respond, open the RetroArch menu and set its buttons under Settings > Input > Port 1 Controls (in some versions it's inside "RetroPad Binds"), then choose **Save Controller Profile** so it sticks. Make sure Start + Select quits, because 240-MP can't stop a takeover script for you.

### Pairing a Bluetooth controller

Once per controller. SSH into the Pi and:

1. Put the controller in pairing mode (see its manual). If it has more than one mode, make sure it's in Bluetooth mode.
2. Run `bluetoothctl`.
3. Type these one at a time: `power on`, `agent on`, `default-agent`, `scan on`.
4. When your controller shows up, copy its address (like `E4:17:D8:C2:0B:0E`).
5. Type `pair ADDRESS`, `trust ADDRESS`, then `connect ADDRESS`. `trust` lets it reconnect after a reboot.
6. Type `exit`.

If `connect` fails, make sure the controller is still in pairing mode and try again. Still failing: `remove ADDRESS` and start over from `scan on`. If there's no Bluetooth adapter at all, try `sudo systemctl enable --now bluetooth`.

## Saves

Set `SAVE_MODE` in `settings.conf`:

**Pi mode (`"pi"`, the default).** The Pi keeps its own save for each game and never writes to your cart. The first time you play a game it starts from a copy of the cart's save, and after that you pick up where you left off on the Pi. The cart keeps its own progress for your real Game Boy.

**Sync mode (`"sync"`).** Every time you play, it loads the cart's save, and when you quit it writes your progress back to the cart, so you can keep going on the Pi or a Game Boy. It only writes if the new save is the same size as the cart's. Writing takes a few seconds after you quit while 240-MP still shows "Running...", so wait for the menu before you pull the cart. Switching to sync means the cart's save wins, so progress you only had on the Pi gets replaced (the old Pi save is kept in `history/`).

Saves live in `~/.local/share/240-MP/gb-operator/saves/`:

- `games/`: the Pi's current save for each game.
- `history/`: the previous save every time it changes, just in case.
- `cart-backups/`: a copy of the cart's save every time the script reads it.

If you've played further on a real Game Boy and want the Pi to pick up from the cart, move that game's file out of `games/`.

I tested both modes with Super Mario Land 2, including checking that the cart's save matched after a sync. Sync mode writes to your actual cart, so keep an eye on those backups the first few times.

## Picture

I tuned the picture by eye on my Sony KV-1380R over the Pi 4's composite out (480i). Every CRT's overscan is a little different, so treat my numbers as a starting point. To adjust, start a game, open the RetroArch menu, and change Settings > Video > Scaling. When it looks right, copy the values into `gb.cfg` (Game Boy) or `gba.cfg` (GBA) in `~/.local/share/240-MP/gb-operator/`.

- **Game Boy:** custom aspect ratio, 512×432 at X 0, Y 48, integer scaling off. The height is exactly 3× the Game Boy screen. An exact 3× width (480) looked too narrow next to a real Game Boy Pocket, so I went with 512 by eye. Integer scaling is off because with it on, a shader pushed my picture off the screen. A light sharp-bilinear shader slightly tunes the image for CRTs.
- **GBA:** custom aspect ratio, 620×376 at X 55, Y 158 with both viewport biases at 0. That shows as the GBA's true 3:2 shape on a 4:3 TV and fits my TV's visible area.

**Game Boy colors.** Game Boy and Game Boy Color games run in Gambatte with **Auto** colorization. Games with a built-in palette (Game Boy Color or Super Game Boy) get it, and the rest use the neutral **GB - Pocket** palette. I also turned on Gambatte's color correction (accurate mode, frontlight position below screen), which looked best on my CRT. It's all in `~/.local/share/240-MP/gb-operator/config/Gambatte/Gambatte.opt`:

- Colors off, everything on the Pocket palette: `gambatte_gb_colorization = "disabled"`, and pick the palette with `gambatte_gb_internal_palette`.
- Force one kind of palette: `"GBC"` or `"SGB"` instead of `"auto"`.
- Back to mGBA for Game Boy games: `GB_EMULATOR="mgba"` in `settings.conf`. Its palette options are in `config/mGBA/mGBA.opt`.

Some built-in palettes aren't pretty, and Auto won't always pick the one you'd like. There's no per-game override yet.

**Menu.** The RetroArch menu is styled to match 240-MP: blue with a thin white border and smoothed text. The colors are in `themes/240mp.cfg`. If the menu sits idle for 90 seconds, the screen goes black to protect your CRT (`menu_screensaver_timeout` in `retroarch.cfg`). That only works while the menu is open, so open it (F1 or your pad's menu button) if you walk away from a game.

**GBA.** GBA games looked rough on my TV, so I added a light sharp-bilinear shader. The original GBA screen had no backlight, so games are extra bright and colorful and can look washed out on a TV. I turned the brightness down a bit with an image-adjustment shader and turned on mGBA's GBA color correction. Both shaders are from libretro's [glsl-shaders](https://github.com/libretro/glsl-shaders) (public domain) and are included here.

## Settings

In `~/.local/share/240-MP/gb-operator/settings.conf`:

- `SAVE_MODE="pi"`: see Saves.
- `GB_EMULATOR`: `"gambatte"` or `"mgba"` for Game Boy and Game Boy Color games. The installer sets it (Gambatte if it finds the core). GBA always uses mGBA, and if the Gambatte core is missing the script falls back to mGBA.
- `AUDIO_DEVICE`: `"default:CARD=Headphones"` sends sound out the 3.5 mm jack, which you want with a composite cable. The installer sets it if it sees composite output turned on. Empty uses RetroArch's default.
- `AUDIO_DRIVER="alsa"`: what works on Pi OS Lite. On a full desktop install with no sound, try `""` (I haven't tested that).
- `SAVES`: where your saves go.
- `THROWBACK`, `CORE` and `GB_CORE`: paths, only if yours are somewhere unusual. They're found automatically.
- `GBA_SHADER="no"` / `GB_SHADER="no"`: turns the GBA or Game Boy shader off.

## Compared to Epilogue's Playback

Playback also copies the game off the cart and runs it in an emulator, but it keeps the cart connected while you play, so real-time clocks and the Game Boy Camera actually work. This script only plays the dumped copy. Normal games play the same, but carts with extra hardware won't fully work.

Epilogue also released an [Operator SDK](https://www.epilogue.co/developers) (needs Operator firmware 10.1.0 or newer). I tried it on my Pi and it can read the Game Boy Camera sensor, but that isn't hooked up to the emulated game, so this script still can't do the live camera. I haven't tried clock carts. For now, use Playback for those.

## Known limits

- **Game Boy Camera:** tested. The cart boots, but the camera view is black because there's no sensor in a ROM dump. Use Playback for the live camera.
- **Clock carts** (Pokémon Gold/Silver/Crystal and similar): the clock won't track the cart, for the same reason. Not tested.
- **Game Boy Color and GBA carts:** not tested through the Operator yet. I didn't have one on hand. The GBA picture settings were tuned with a ROM file in RetroArch.
- **Rumble carts and HDMI:** not tested. I only run composite.

What I have tested: Game Boy carts (Tetris and Super Mario Land 2) with the remote, the Micro and an Xbox controller, including saves.

## Troubleshooting

- Setup didn't finish? Check `~/gb-operator-setup.log`.
- A game didn't start? Check `~/.local/share/240-MP/gb-operator/last-run.log`.
- "No cartridge detected": reseat the cart. If the Pi still can't see the Operator, Epilogue's [Linux setup page](https://www.epilogue.co/support/getting-started/linux-setup) has a one-line command that fixes USB access.
- Stuck in RetroArch with no way out: SSH in and run `pkill retroarch`.
- The screen doesn't hand back to 240-MP: try `tty = yes` in `user_scripts/gb-operator.txt`. That needs the udev rule from the 240-MP Scripts wiki page.

## Uninstall

```
rm -r ~/.local/share/240-MP/gb-operator ~/.local/share/240-MP/user_scripts/gb-operator.sh ~/.local/share/240-MP/user_scripts/gb-operator.txt
```

That also deletes the Pi's saves, so copy `gb-operator/saves` somewhere first if you want them. Then rescan scripts in 240-MP.

## A note on how this was made

Built with AI help (Claude). Tested on my own Pi, TV and controllers.

## Thanks

To anthonycaccese for the incredible 240-MP, Nathan Kellenicki for Throwback, the mGBA and RetroArch folks, and Epilogue for the GB Operator.

## License

MIT
