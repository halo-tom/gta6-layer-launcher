# GTA VI layer launcher

A small Windows launcher for the community compatibility layers that run an Xbox Series
build of the title on a PC. It does not contain, download or unlock anything: it starts a
runtime **you built yourself** against a dump **you own**.

The point is not the start button. It is that the switches which were actually measured on
a reference machine are baked into presets, so the traps that cost a day of testing are
skipped.

## What it does

- Finds the game executable in a folder you pick (`MicrosoftGame.Config` not required; it
  looks for the title executable, then any `.exe`).
- Starts one of two runtimes:
  - **ScarlettPort** (`scarlett.exe`) - furthest along of the public trees measured here.
  - **cool_fox** (`victory.exe`) - the older tree that rendered correctly first.
- Three presets, each with the frame time measured on the reference machine (RTX 5070 Ti
  16 GB, Core Ultra 7 265K, 31.5 GB RAM, Windows 11):

| Preset | Engine | Profile | Render | Measured |
|---|---|---|---|---|
| Sharp 4K | ScarlettPort | series-x | 1080p, upscaled by the title to 4K | **15.8 fps / 63 ms** |
| Smooth 1080p | ScarlettPort | series-s | 720p, upscaled by the title to 1080p | **20.4 fps / 49 ms** (248 world samples) |
| Legacy | cool_fox | series-s | 720p | **9.1 fps / 110 ms** |

- **Prepare caches** runs the runtime's own resumable cache build in a separate window
  (`scarlett shaders`, then `scarlett warm`). Cached work is kept if you stop it.
- **Per-frame log** asks the runtime to write `frames.csv`, so a run can be measured
  afterwards instead of guessed at.
- Remembers the folder, engine and preset in `%APPDATA%\GTA6LayerLauncher\config.json`.

## What it deliberately does not do

- No game files, keys, dumps or download links, ever.
- No engine binaries are shipped or fetched: point it at a build you made (see below).
- It does not touch the title's settings, saves or caches beyond what the runtime does.

## Requirements

- Windows 10/11 x64.
- PowerShell 5.1 (included with Windows) - no modules to install.
- A compatibility runtime you built, and your own copy of the title.

## Building a runtime (once)

ScarlettPort:

```powershell
git clone https://github.com/ZigZagBoi1/ScarlettPort
cd ScarlettPort
.\scripts\setup-scarlett.ps1 -SkipPrecompile
```

cool_fox:

```powershell
git clone https://github.com/DoubleGhosty/cool_fox
cd cool_fox
cargo build --release -p victory
```

Then point **Engine -> Browse...** at `engine\target\release\scarlett.exe` or
`target\release\victory.exe`.

## Notes from the measurements

- The title's own upscaler multiplies its output by 2/3: a 4K output renders 1440p, a 1080p
  output renders 720p. This is why "1080p" looks soft on a 4K screen.
- Forcing that scale to **1.0** crashes the title on both runtimes; 0.5 is safe and gives a
  true 1080p render at a 4K output, which is the **Sharp 4K** preset.
- Changing the output size away from 4K (to 1440p or 1080p) crashed the title on the build
  tested here, so the launcher does not offer it.
- Frame rate is dominated by memory traffic, not by resolution: 4K at 1440p render and 4K at
  1080p render differed by 9 ms, while dropping the *output* to 1080p saved more than that.
- A first run without warmed pipelines drops draws and stalls for seconds at a time. Run
  **Prepare caches** once; it takes about 25 minutes here and removes both.

## Roadmap

- Read the last run's `frames.csv` and show median / 1% low in the window.
- Detect a newer upstream release and link to it (no auto-download).
- Export a measurement report for an upstream issue.

## Licence

MIT. The runtimes it launches are GPL-3.0-or-later and stay under their own licences; this
launcher contains none of their code.
