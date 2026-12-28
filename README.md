# GB Operator for 240-MP

I wanted to play my actual Game Boy carts on my CRT through [240-MP](https://github.com/anthonycaccese/240-MP), so I made this. Put a cart in your [Epilogue GB Operator](https://www.epilogue.co/), pick **GB Operator** from 240-MP's main menu, and the game starts in RetroArch. Quit RetroArch and you're back in 240-MP.

https://github.com/user-attachments/assets/a9953e18-d486-4e82-92ff-711b67a820b4

- Plays Game Boy (and should play Game Boy Color and GBA) carts straight from the Operator, with no ROM files to manage.
- Keeps your progress on the Pi, with an optional mode that syncs saves back to the cart.
- Works with a keyboard or remote, and most USB or Bluetooth gamepads.
- Comes with picture settings tuned for a CRT.

It's a takeover script for 240-MP's [Scripts module](https://github.com/anthonycaccese/240-MP/wiki/Module%3A-Scripts). I'm assuming you already have 240-MP running on your TV. The 240-MP wiki covers that part.

**Already have 240-MP set up?** Jump to [Quick install](#quick-install-easiest-if-240-mp-is-already-set-up). It's a few commands and installs everything this needs.

My setup: Raspberry Pi 4 running Raspberry Pi OS Lite (64-bit), composite out to a Sony KV-1380R, GB Operator on USB.

## Install

All the commands in this README run on the Pi. Since 240-MP takes over the screen, the easiest way is to SSH in from another computer, for example `ssh adminname@192.168.1.100` (use your own username and your Pi's name or IP address). SSH has to be turned on, which you can do when you set up the SD card in Raspberry Pi Imager.

### Quick install (easiest, if 240-MP is already set up)

> [!TIP]
> **Recommended.** If 240-MP is already running on your Pi, this installs everything below that's missing and sets the script up:
>
> ```
> sudo apt install -y git
> git clone https://github.com/positroncollider/240mp-gb-operator.git
> cd 240mp-gb-operator
> ./setup.sh
> ```
>
> It lists what it's about to install and asks first (add `--yes` to skip the question, `--dry-run` to only see the list, or `--no-gambatte` to skip building the Gambatte core). Re-running it is safe.

Prefer to do each step yourself, or not on a system with `apt`? Open **Manual install** further down (click its arrow to expand it).

**What the installer does** (`install.sh`, which `setup.sh` runs for you): it checks for RetroArch, the mGBA core, the Gambatte core (optional) and Throwback, then copies the script into 240-MP's scripts folder and sets up everything else: its own RetroArch settings (separate from any RetroArch setup you already have), the picture settings, the GBA shader, the menu colors, controller profiles, the save folders, and sound out the 3.5 mm jack if you're using composite. **What it doesn't do:** install RetroArch, mGBA, Gambatte or Throwback for you (`setup.sh` does that), or pair Bluetooth controllers.

### Turn it on in 240-MP

In 240-MP, go to **Settings > Scripts > Rescan Scripts** and make sure **Scripts > Enabled** is on. **GB Operator** should show up on the main menu.

The script goes in `~/.local/share/240-MP/user_scripts/`, and everything else (settings, picture settings, saves, log) goes in `~/.local/share/240-MP/gb-operator/`. To update later, run `git pull` in the `240mp-gb-operator` folder and then `./install.sh` again. It keeps your settings, picture changes and saves.

<details>
<summary><b>▶ Manual install (click to expand)</b></summary>

Use this if you'd rather run each step yourself, or you're not on a system with `apt`. It does the same thing as the quick install.

#### 1. What you need first

- 240-MP on a Raspberry Pi.
- An Epilogue GB Operator plugged into the Pi over USB.
- [Throwback](https://github.com/nathankellenicki/throwback), a command line tool for the GB Operator by Nathan Kellenicki (it's an independent project, not from Epilogue). I'm on 2.1.0. To install it:
  ```
  curl -fsSL https://raw.githubusercontent.com/nathankellenicki/throwback/main/scripts/install.sh | sh
  ```
- RetroArch and the mGBA core (I'm on RetroArch 1.20.0 and mGBA 0.10.5):
  ```
  sudo apt install retroarch libretro-mgba
  ```
- The Gambatte core, which this script uses for Game Boy and Game Boy Color games (mGBA still handles GBA). Raspberry Pi OS's `libretro-gambatte` package is an old 2016 snapshot, so I build the current one. It takes a few minutes on a Pi 4:
  ```
  sudo apt install build-essential git
  git clone --depth 1 https://github.com/libretro/gambatte-libretro ~/gambatte-libretro
  cd ~/gambatte-libretro && make -f Makefile.libretro -j4
  sudo cp gambatte_libretro.so /usr/lib/aarch64-linux-gnu/libretro/
  ```
  Gambatte is optional. Without it, Game Boy games run on mGBA instead. I built it this way on my Pi 4. The last command copies it to the folder where Raspberry Pi OS keeps its cores.

You don't need a BIOS file. If you skip any of these, the installer will tell you what's missing and how to get it.

#### 2. Run the installer

```
git clone https://github.com/positroncollider/240mp-gb-operator.git
cd 240mp-gb-operator
./install.sh
```

Then turn it on in 240-MP (see above).

</details>

## How it works

1. It uses [Throwback](https://github.com/nathankellenicki/throwback) to dump the cart to a temp folder.
2. It checks the cart header to tell Game Boy / Game Boy Color from GBA.
3. It loads your save (see Saves below).
4. It starts RetroArch with Gambatte for Game Boy and Game Boy Color games (or mGBA for GBA, and as a fallback), using its own settings so your normal RetroArch setup (if installed) isn't touched.
5. When you quit, your progress is saved on the Pi. Nothing gets written back to the cart unless you turn that on.

A cart takes about 5 seconds to boot. It takes about 10 when it also has to read the cart's save: the first time you play a game, and every time in sync mode (see Saves).

## Controls

I've tested with:

- An [Air Mouse Remote MX3 Pro](https://www.amazon.com/dp/B0FGJ9YFH9) (the 2.4 GHz kind with a USB dongle), using its keyboard.
- An [8BitDo Micro](https://www.8bitdo.com/micro/) in D (gamepad) mode over Bluetooth.
- An Xbox Wireless Controller plugged directly into the Pi with a USB cable.

Other gamepads should work too, but I haven't tried any. USB pads work as soon as you plug them in. Bluetooth pads need to be paired with the Pi once first (with `bluetoothctl`).

### Pairing a Bluetooth controller

You only do this once per controller. These are the standard `bluetoothctl` steps (not specific to this script). SSH into the Pi and:

1. Put the controller in pairing mode (see its manual). If it has more than one mode, make sure it's in Bluetooth mode.
2. Start the tool: `bluetoothctl`
3. At its prompt, type these one at a time: `power on`, then `agent on`, then `default-agent`, then `scan on`.
4. Wait for your controller to show up in the list, and copy its address (six pairs of letters and numbers, like `E4:17:D8:C2:0B:0E`).
5. Type `pair ADDRESS`, then `trust ADDRESS`, then `connect ADDRESS` (using your controller's address). `trust` is what lets it reconnect by itself after a reboot.
6. Type `exit`.

If `connect` fails, make sure the controller is still powered on and in pairing mode, then run it again. If it keeps failing, type `remove ADDRESS` and start over from `scan on`. If `bluetoothctl` can't find a Bluetooth adapter at all, try `sudo systemctl enable --now bluetooth` first.

**Keyboard (default):** RetroArch's standard keys. Arrow keys for the D-pad, X is A, Z is B, Enter is Start, Right Shift is Select, Esc quits back to 240-MP (press it twice: RetroArch asks you to confirm), and F1 opens the RetroArch menu.

**8BitDo Micro:** put the switch on the bottom in **D** mode and pair it over Bluetooth. **Start + Select** quits back to 240-MP in one press, and the **Heart** button opens the RetroArch menu. (The included Micro profile has a small fix so its D-pad works over Bluetooth.)

**Xbox controller (and most gamepads):** **Start + Select** quits back to 240-MP here too (tested with the Xbox controller over USB). On the Xbox controller, the Xbox button opens the RetroArch menu.

**Other gamepads:** the package includes RetroArch's [controller profiles](https://github.com/libretro/retroarch-joypad-autoconfig), so a lot of pads are set up automatically. If yours doesn't respond, open the RetroArch menu (F1 on a keyboard) and set up its buttons under Settings > Input > Port 1 Controls (in some RetroArch versions it's inside a "RetroPad Binds" menu), then choose **Save Controller Profile** on that same screen so it sticks. Make sure Start + Select quits, because 240-MP can't stop a takeover script for you.

## Saves

There are two save modes, set with `SAVE_MODE` in `settings.conf`:

**Pi mode (`"pi"`, the default).** The Pi keeps its own save for each game, and your cart is never written to. The first time you play a game, it starts from a copy of the cart's save. After that, you pick up where you left off on the Pi, and the cart keeps its own progress for when you play it on a real Game Boy.

**Sync mode (`"sync"`).** Every time you play, it loads the save from the cart, and when you quit it writes your progress back to the cart. That way you can keep going on the Pi or on a Game Boy. It only writes if the new save is the same size as the cart's, so a weird save never gets written. Writing takes a few seconds after you quit, while 240-MP still shows "Running...", so wait until you're back at the menu before you pull the cart. Switching to sync mode means the cart's save wins, so any progress you only had on the Pi gets replaced (the old Pi save is kept in `history/`).

Where things go, in `~/.local/share/240-MP/gb-operator/saves/`:

- `games/`: the Pi's current save for each game, named after the game.
- `history/`: the previous save every time it changes, just in case.
- `cart-backups/`: a copy of the cart's save every time the script reads it.

In Pi mode, if you've played further on a real Game Boy and want the Pi to pick up the cart's progress, move that game's file out of `games/`. The next time you play, it starts from the cart's save again.

I tested both modes with Super Mario Land 2, including checking that the save on the cart matched after a sync. Sync mode writes to your actual cart, so keep an eye on those backups the first few times.

## Picture

I tuned the picture by eye on my Sony KV-1380R over the Pi 4's composite out (480i). Every CRT's overscan is a little different, so treat my numbers as a starting point.

To adjust it, start a game, open the RetroArch menu, and change things under Settings > Video > Scaling. When you like it, copy the values into `gb.cfg` (Game Boy) or `gba.cfg` (GBA) in `~/.local/share/240-MP/gb-operator/`.

- **Game Boy:** a custom aspect ratio, 512×432 at X 0, Y 48, with integer scaling off. The height is exactly 3× the Game Boy screen. The width is a compromise: an exact 3× (480) looked too narrow next to a real Game Boy Pocket, so I settled on 512 by eye. I left integer scaling off because with it on, turning on a shader in RetroArch's menu pushed my picture off the screen. I only tested this on one TV, so if it looks off on yours, change the width, X and Y in `gb.cfg` (or in the RetroArch menu while a game is running) to taste.
- **GBA:** a custom aspect ratio, 624×416 positioned at X 54, Y 96, sized to fit inside my TV's visible area.

Game Boy and Game Boy Color games run in **Gambatte** with its **Auto** colorization: games that have a built-in palette (Game Boy Color or Super Game Boy) get it, and the rest use the neutral **GB - Pocket** palette. I also turned on Gambatte's color correction (Color Correction, accurate mode, frontlight position below screen), which looked best on my CRT. All of this is in `~/.local/share/240-MP/gb-operator/config/Gambatte/Gambatte.opt`:

- To turn the colors off and keep everything on the Pocket palette, set `gambatte_gb_colorization = "disabled"` and pick the palette with `gambatte_gb_internal_palette`.
- To force one kind of palette, use `"GBC"` or `"SGB"` instead of `"auto"`.
- To get mGBA back for Game Boy games, set `GB_EMULATOR="mgba"` in `settings.conf` (see Settings). mGBA's palette options live in `config/mGBA/mGBA.opt`.

Some games' built-in palettes aren't pretty, and Auto sometimes picks a palette you'd rather not have. There's no per-game override yet.

The RetroArch menu is styled to match 240-MP: blue with a thin white border, and smoothed text so it's readable on a CRT. The colors are in `themes/240mp.cfg`.

GBA games needed a little more help. They looked rough on my TV, so I added a light shader that keeps the picture sharp (sharp-bilinear). GBA games were also made extra bright and colorful because the original GBA screen had no backlight, so they can look washed out on a TV. To tone that down, I turned the brightness down a bit (with the image-adjustment shader) and turned on mGBA's GBA color correction. Both shaders are from libretro's [glsl-shaders](https://github.com/libretro/glsl-shaders) (public domain) and are included here.

## Settings

These live in `~/.local/share/240-MP/gb-operator/settings.conf`:

- `SAVE_MODE="pi"`: where your progress lives. See Saves below.
- `AUDIO_DEVICE`: `"default:CARD=Headphones"` sends sound out the Pi's 3.5 mm jack (what you want with a composite A/V cable). The installer sets this for you if it sees composite output turned on. Leave it empty to use RetroArch's default.
- `AUDIO_DRIVER="alsa"`: what works on Pi OS Lite. If you run 240-MP on a full desktop install and get no sound, try `""` (RetroArch's default). I haven't tested that.
- `SAVES`: where your saves go.
- `GB_EMULATOR`: `"gambatte"` or `"mgba"`, the emulator for Game Boy and Game Boy Color games. The installer sets it (Gambatte if it finds the core). GBA always uses mGBA. If the Gambatte core is missing, the script uses mGBA.
- `THROWBACK`, `CORE` and `GB_CORE`: paths, only if yours are somewhere unusual. They're found automatically.
- `GBA_SHADER="no"` turns the GBA shader off.

## Compared to Epilogue's Playback

Playback also copies the game off the cart and runs it in an emulator, but it keeps the cart connected while you play, so things like real-time clocks and the Game Boy Camera actually work. This script only plays the dumped copy. Normal games play the same, but carts with extra hardware won't fully work.

Epilogue also released an [Operator SDK](https://www.epilogue.co/developers) (it needs Operator firmware 10.1.0 or newer). I tried it on my Pi and it can read the Game Boy Camera sensor, but that isn't hooked up to the emulated game, so this script still can't do the live camera. I haven't tried clock carts. For now, use Playback for those.

## Known limits

- **Game Boy Camera:** I tested this one. The cart boots, but the camera view is just black, because there's no camera sensor in a ROM dump. Use Playback if you want the live camera.
- **Clock carts** (Pokémon Gold/Silver/Crystal and similar): the clock won't track the cart, for the same reason. Not tested.
- **Game Boy Color and GBA carts:** not tested through the Operator yet, since I didn't have one on hand. The GBA picture settings were tuned with a ROM file in RetroArch.
- **Rumble carts:** not tested.
- **HDMI:** not tested, I only run composite.

What I have tested: Game Boy carts (Tetris and Super Mario Land 2) with the remote, the Micro and an Xbox controller, including saves.

## Troubleshooting

- Something didn't work? Check `~/.local/share/240-MP/gb-operator/last-run.log`.
- "No cartridge detected": reseat the cart. If the Pi still can't see the Operator, Epilogue's [Linux setup page](https://www.epilogue.co/support/getting-started/linux-setup) has a one-line command that fixes USB access.
- Stuck in RetroArch with no way out: SSH in and run `pkill retroarch`.
- The screen doesn't hand back to 240-MP properly: try `tty = yes` in `user_scripts/gb-operator.txt`. That needs the udev rule from the 240-MP Scripts wiki page.

## Uninstall

```
rm -r ~/.local/share/240-MP/gb-operator ~/.local/share/240-MP/user_scripts/gb-operator.sh ~/.local/share/240-MP/user_scripts/gb-operator.txt
```

That also deletes the Pi's saves, so copy `gb-operator/saves` somewhere first if you want to keep them. Then rescan scripts in 240-MP.

## A note on how this was made

Built with AI help (Claude). Tested on my own Pi, TV and controllers.

## Thanks

To anthonycaccese for the incredible 240-MP, Nathan Kellenicki for Throwback, the mGBA and RetroArch folks, and Epilogue for the GB Operator.

## License

MIT
