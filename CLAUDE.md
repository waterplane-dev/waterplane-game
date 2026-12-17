# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Waterplane Game is a small Android side-scroller in which you fly the waterplane logo. It is one of the two demo apps for waterplane's open-source launch; the other is `~/dev/child-paint`, which sets the bar for what "publishable" means here. Read README.md for the gameplay rules.

## Build and run

```sh
./build.sh   # → build/waterplane-game-<VERSION>.apk and .aab
```

- There is no Gradle. `build.sh` calls aapt2, javac (`--release 11`), d8, zipalign and apksigner from Android SDK build-tools 36.1.0 and platform 36 directly, and assembles the Play bundle with a pinned bundletool (downloaded to `~/.cache/bundletool/`, hash-checked) signed by jarsigner. Target SDK is 36 because Play refuses lower for new apps and updates since 2026-08-31. Bump `VERSION` and `VERSION_CODE` at the top of `build.sh`.
- Google Play: listed as "Waterplane Game", package `dev.waterplane.game` (permanent). The name and the dusk-scene icon (`brand/icon-src.svg`, the inverse of the waterplane app icon) exist so it is never mistaken for the waterplane app, which has its own listing; keep the launcher icon unlike the app's. `fastlane release` uploads `build/*.aab` (build it signed first) as a draft to the internal track, `fastlane listing` only the store text and images; the service-account key is `~/.config/waterplane-game/play-api.json`.
- Signing: `build.sh` uses the `UPLOAD_*` environment first, then `keystore.properties` (gitignored; format in `keystore.properties.example`), then `~/.android/debug.keystore`. A machine-local `signed.local.sh` (gitignored) may fill `UPLOAD_*` and run `build.sh`; `CLAUDE.local.md` says how, where present. Never write a password into a tracked file. Passwords reach apksigner/jarsigner via the environment, never as arguments.
- There are no tests and no lint. To verify a change, run the game on an emulator and look at screenshots.
- Sound check without a device: `./tools/render-sfx.sh` runs a scripted flight through the real mixer on the desktop JVM and writes `build/sfx.wav`. Inspect levels with `ffmpeg -i build/sfx.wav -af volumedetect -f null -`. Headless emulators cannot be heard.
- Launcher icon: an adaptive icon (`res/mipmap-anydpi-v26/ic_launcher.xml`) whose layers `./tools/icon.sh` renders from `brand/icon-bg.svg` and `brand/icon-fg.svg` with headless Chrome. Edit those together with `brand/icon-src.svg` (the Play icon and the legacy `ic_launcher.png`).
- Autopilot: `adb shell am start -n dev.waterplane.game/.MainActivity --ez autopilot true` makes the game steer itself through the gaps. `docs/demo.gif` was recorded this way.
- `.waterplane-shared/builds.json` defines the phone's "Game APK" build button, which runs `./build.sh`. Build outputs are collected into `.claude/outbox/` automatically; never copy an APK there by hand.

## Emulator

Other emulators may already be running on this machine for other sessions, and adb can hang on them. Leave them alone. Boot your own headless phone instead:

```sh
emulator -avd wp_p8pro_1 -port 5580 -no-window -no-audio -no-snapshot-save -read-only &
adb -s emulator-5580 ...            # always pass -s
adb -s emulator-5580 emu kill       # when done
```

- The game runs in landscape, 2992×1344 on this AVD. The FLY button is at about `input tap 1735 907`.
- Don't call a bare `wait` in a script that started the emulator in the background; it waits for the emulator too and hangs.
- The black strip on the left of landscape screenshots is the emulated camera cutout, not a game bug.

## Architecture

The whole game is three files in `src/dev/waterplane/game/`. `Sfx` does all audio (below). `MainActivity` sets up the fullscreen window and passes back-press and pause to the view. Everything else is in `GameView`:

- **Loop:** `onDraw` measures `dt` (capped at 1/30 s), calls `update(dt)` then `render(c)`, and schedules the next frame with `postInvalidateOnAnimation()`. There is no separate thread or SurfaceView.
- **States:** `MENU → READY → PLAY → DEAD | WIN`. A tap on DEAD or WIN is ignored for the first 0.8 s.
- **Units:** every size is a multiple of `u`, which is 1% of the screen height, so the layout is the same on every phone. The sea is at `seaY = 80u` and the plane's x position is fixed at `PX = 0.24·W`.
- **World:** `cam` is the scroll distance in pixels, and obstacles (`Ob`) store world x, so their screen x is `o.x - cam`. `spawn()` generates gates (a storm cloud from above plus a rock spire or lighthouse from below, around a gap centre stored in the cloud's `y`), reefs and cursor pickups ahead of the camera. It places the finish line at `levelLen`.
- **Difficulty:** the static arrays at the top of `GameView` (`SPEED`, `GAP`, `SPACING`, `BURN`, `CRASH_V`, `SHIFT`) are indexed by `diff` (0 Easy, 1 Normal, 2 Hard). The level ramps up speed and narrows gaps as it progresses.
- **Mechanics:** holding climbs and burns `fuel` (shown as "TOKENS"). Touching the sea faster than `CRASH_V` crashes; otherwise the plane skims and refuels.
- **Rendering:** everything is drawn procedurally with `Canvas` and `Path`; there are no image assets except the launcher icon. The plane is the logo's chevron, drawn in the logo's 512-unit coordinates and scaled by `PLANE * u / 214`. Particles live in a fixed ring buffer of parallel arrays, in screen space, and scroll with the world.
- **Persistence:** SharedPreferences `waterplane` stores `best<diff>`, `stars<diff>` and `diff`.
- **Audio (`Sfx`):** every sound is synthesized into float arrays at startup; there are no audio files. One thread mixes up to 8 one-shot voices with two continuous layers (engine hum, whose pitch follows `engine(level)`, and skim noise) into a single streaming `AudioTrack`. `GameView.update()` sets the engine level every frame. The thread starts in `resume()` and stops in `pause()`. Mute is the pref `mute`.

## Gotchas

- Paints are shared and reused. Calling `setColor` also sets alpha, and a shader is tinted by the paint's alpha. So call `fill.setColor(0xFFFFFFFF)` before setting a gradient shader, and `fill.setShader(null)` before drawing a plain colour. Skipping either has already caused faded buttons.
- Obstacle shapes are built once at spawn time, in local coordinates. Merge overlapping shapes with `Path.op(UNION)` (see `union()`); otherwise their outlines show every internal circle.
- Colours come from the waterplane brand (`NIGHT`, `SEA`, `AMBER`, `CORAL`, `FOAM`); the source is `~/dev/waterplane-public/brand/icon.svg`.
- No network, ads or analytics. CONTRIBUTING.md and SECURITY.md promise that.
