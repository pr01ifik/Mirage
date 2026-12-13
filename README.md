<p align="center"><img src="docs/icon.png" width="128" alt="Mirage icon"></p>

<h1 align="center">Mirage</h1>

<p align="center">Use your own videos as animated wallpapers on macOS.</p>

<p align="center">
  <a href="https://github.com/pr01ifik/Mirage/releases/latest"><img src="https://img.shields.io/github/v/release/pr01ifik/Mirage?label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-26%2B-blue" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Apple%20silicon-arm64-lightgrey" alt="Apple silicon">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-orange" alt="Swift">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license"></a>
</p>

<p align="center"><img src="docs/screenshot.png" width="460" alt="Mirage settings window"></p>

Mirage is a small settings app plus a native wallpaper extension. Your videos show up directly in **System Settings › Wallpaper**, next to Apple's own wallpapers.

## Features

- Your videos appear in System Settings › Wallpaper, with generated thumbnails
- Supports `.mov`, `.mp4` and `.m4v`
- Pick any folder as your video library (default: `/Users/Shared/Mirage/Videos`)
- Adjustable playback speed, from 0.25× to 2×
- Fill the screen or fit the video
- Right-click a wallpaper to show it in Finder, open the video folder or open Mirage's settings
- Fully sandboxed, no network access
- Available in English, Spanish and French

## Install

**1. Download the installer** from the [latest release](https://github.com/pr01ifik/Mirage/releases/latest) and open it, or run in a terminal:

```bash
curl -L https://github.com/pr01ifik/Mirage/releases/latest/download/Mirage.pkg -o /tmp/Mirage.pkg && sudo installer -pkg /tmp/Mirage.pkg -target /
```

**2. Add videos** to your video folder (open Mirage to see or change it).

**3. Choose your wallpaper** in System Settings › Wallpaper.

> The installer is ad-hoc signed (no Apple Developer ID). If macOS blocks it after a double-click, install it from the terminal with the command above, or right-click the file and choose Open.

### Build from source

Requires macOS 26, Apple silicon and the Xcode command line tools.

```bash
git clone https://github.com/pr01ifik/Mirage.git && cd Mirage && MIRAGE_SIGN_IDENTITY=- ./build.sh && sudo installer -pkg build/Mirage.pkg -target /
```

`MIRAGE_SIGN_IDENTITY=-` signs ad-hoc. To sign with your own certificate instead, list your identities with `security find-identity -v -p codesigning` and set `MIRAGE_SIGN_IDENTITY="Apple Development: Your Name (TEAMID)"`.

## Uninstall

```bash
sudo rm -rf /Applications/Mirage.app /Users/Shared/Mirage
```

## Project layout

| Path | Description |
| --- | --- |
| `app/` | Settings app (SwiftUI): video folder, speed, display mode |
| `ext/` | Wallpaper extension that lists the videos and plays them |
| `ext/iface/` | Hand-written Swift interfaces for Apple's private wallpaper frameworks |
| `*/*.lproj` | Localized strings (English, Spanish, French) |
| `pkg/` | Installer layout (logo, distribution file) |
| `build.sh` | Builds, signs and packages everything |

## Disclaimer

Mirage relies on Apple's private `WallpaperExtensionKit` framework, which is undocumented and may change or break with any macOS update. It is not affiliated with Apple.

## License

[MIT](LICENSE)
