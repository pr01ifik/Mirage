<p align="center"><img src="docs/icon.png" width="128" alt="Mirage icon"></p>

<h1 align="center">Mirage</h1>

Mirage lets you use your own videos as animated wallpapers on macOS 26 (Tahoe). It ships as a small settings app plus a native wallpaper extension, so your videos show up directly in **System Settings › Wallpaper**.

## Features

- Appears in System Settings › Wallpaper, with thumbnails generated from your videos
- Supports `.mov`, `.mp4` and `.m4v` files
- Choose any folder as your video library (default: `/Users/Shared/Mirage/Videos`)
- Adjustable playback speed (0.25× – 2×)
- Display mode: fill the screen or fit the video
- Right-click a wallpaper to show it in Finder, open the video folder or open Mirage's settings
- Localized in English, Spanish and French

## Requirements

- macOS 26.0 or later, Apple silicon
- Xcode command line tools (`swiftc`, `actool`, `pkgbuild`)
- An Apple Development signing certificate

## Download

Grab the ready-to-use installer: [`dist/Mirage.pkg`](dist/Mirage.pkg) (ad-hoc signed, shows the Mirage logo). Or from a terminal:

```bash
curl -L https://github.com/pr01lifik/Mirage/raw/main/dist/Mirage.pkg -o /tmp/Mirage.pkg && sudo installer -pkg /tmp/Mirage.pkg -target /
```

## Quick install (from source)

```bash
git clone https://github.com/pr01lifik/Mirage.git && cd Mirage && MIRAGE_SIGN_IDENTITY=- ./build.sh && sudo installer -pkg build/Mirage.pkg -target /
```

This builds Mirage from source with an ad-hoc signature and installs it in `/Applications`. If macOS refuses to load the extension, build with a real signing identity (see below).

## Building

1. Find your signing identity with `security find-identity -v -p codesigning`.
2. Export it and run the build:

```bash
export MIRAGE_SIGN_IDENTITY="Apple Development: Your Name (TEAMID)"
./build.sh
```

This produces `build/Mirage.app` and an installer, `build/Mirage.pkg`. Install the app in `/Applications` (the extension looks for it there), then open System Settings › Wallpaper and pick one of your videos.

## Project layout

| Path | Description |
| --- | --- |
| `app/` | Settings app (SwiftUI): video folder, speed, display mode |
| `ext/` | Wallpaper extension that lists the videos and plays them |
| `ext/iface/` | Hand-written Swift interfaces for Apple's private wallpaper frameworks |
| `*/*.lproj` | Localized strings (English, Spanish, French) |
| `build.sh` | Builds, signs and packages everything |

## Note

Mirage relies on Apple's private `WallpaperExtensionKit` framework, which is undocumented and may change with any macOS update.
