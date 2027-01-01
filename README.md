# Hiker Summit

A watch face for the Garmin Instinct 2X Solar. A hiker climbs a mountain as you
walk, and reaches the flag when you hit the daily step goal.

![Layout preview](docs/preview.png)

*Drawn by `tools/preview.py` with sample data. It matches Garmin's simulator.*

- **Round window:** steps today. The footprints become a flag at the goal.
- **Mountain:** the outline is your heart rate over the last 4 hours, oldest on the
  left, with your heart rate now at its right end.
- **Climb:** the mountain fills, and the hiker moves right, as you get closer to your
  step goal. At the goal a flag goes up on the highest point.
- **Time:** four digits on the 24-hour clock, with seconds beside it while
  your wrist is raised.
- **Also shown:** Body Battery (under the seconds), battery and date.
- **Goal:** follows your Garmin step goal, including the automatic one. To use a
  different number, open the face's settings in the Connect IQ app and choose your own.

Month names are in English only. The app asks for one permission,
SensorHistory, to read Body Battery.

## Status

Builds with SDK 9.3.1 and runs in the simulator. Still to do:

- [x] Build with the Connect IQ SDK
- [x] Check the layout in the simulator
- [ ] Try it on a real Instinct 2X
- [ ] Submit to the Connect IQ Store

## Build it on Windows

Quick way: double-click `setup-and-run.cmd`. It installs Java and the VS Code extension,
creates a developer key in `Documents\Garmin developer key`, then builds and starts the
simulator. You download the SDK yourself, because Garmin asks you to sign in.

By hand:

1. Install [Visual Studio Code](https://code.visualstudio.com/) and a Java JDK (17 or later).
2. Install the [Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/).
   Sign in, download the latest SDK, and download the **Instinct 2X Solar** device.
3. In VS Code, install Garmin's **Monkey C** extension.
4. Open this folder, press `Ctrl+Shift+P`, and run **Monkey C: Generate a Developer Key**.
   Keep the key outside this folder and back it up: every store update needs the same key.
5. Open `source/HikerSummitView.mc`, press `F5`, and pick **instinct2x** to start the simulator.

To put it on your watch, run **Monkey C: Build for Device**, connect the watch by
USB, and copy the `.prg` file into its `GARMIN/Apps` folder.

For the store, double-click `export-for-store.cmd` and upload `bin/HikerSummit.iq`. The text
and images for the listing are in `store/`.

## Layout

| Path | What it holds |
|---|---|
| `source/` | Watch face code |
| `resources/` | Fonts, artwork, text and settings |
| `store/` | Store description and images |
| `tools/make_assets.py` | Regenerates the fonts, hiker and icon |
| `tools/preview.py` | Draws the preview image |

## Credits

Text is made into bitmaps from Barlow Condensed Bold, under the
[SIL Open Font License 1.1](resources/fonts/OFL.txt). The time and seconds are
seven-segment digits drawn by `tools/make_assets.py`.
