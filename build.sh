#!/bin/zsh
# Builds Mirage (app + extension), assembles the bundles, signs them and creates the installer package.
set -e
cd "$(dirname "$0")"
SDK=$(xcrun --sdk macosx --show-sdk-path)
# Signing identity: export MIRAGE_SIGN_IDENTITY="Apple Development: Your Name (TEAMID)"
# (list yours with: security find-identity -v -p codesigning)
IDENT="${MIRAGE_SIGN_IDENTITY:?Set MIRAGE_SIGN_IDENTITY to your code signing identity}"
OUT=build; APP=$OUT/Mirage.app; EXT=$APP/Contents/Extensions/MirageWallpaper.appex
rm -rf $OUT; mkdir -p $APP/Contents/MacOS $EXT/Contents/MacOS mod

# Modules Swift écrits à la main pour les frameworks privés d'Apple
swiftc -frontend -compile-module-from-interface -sdk $SDK ext/iface/WallpaperTypes.swiftinterface -module-name WallpaperTypes -o mod/WallpaperTypes.swiftmodule
swiftc -frontend -compile-module-from-interface -sdk $SDK -I mod ext/iface/WallpaperExtensionKit.swiftinterface -module-name WallpaperExtensionKit -o mod/WallpaperExtensionKit.swiftmodule

PF=$SDK/System/Library/PrivateFrameworks
swiftc -parse-as-library -Onone -sdk $SDK -target arm64-apple-macos26.0 -I mod -F $PF \
  -framework WallpaperExtensionKit -framework WallpaperTypes -framework ExtensionFoundation \
  -Xlinker -e -Xlinker _EXExtensionMain -o $EXT/Contents/MacOS/MirageWallpaper ext/Main.swift ext/Player.swift
swiftc -parse-as-library -O -sdk $SDK -target arm64-apple-macos26.0 -o $APP/Contents/MacOS/Mirage app/main.swift

cp ext/Info.plist $EXT/Contents/Info.plist
mkdir -p $EXT/Contents/Resources; cp -R ext/*.lproj $EXT/Contents/Resources/
mkdir -p $APP/Contents/Resources
# Icône clair/sombre (Icon Composer) → Assets.car + AppIcon.icns de secours
xcrun actool app/AppIcon.icon --compile $APP/Contents/Resources --output-format human-readable-text --notices --warnings --errors --output-partial-info-plist $OUT/icon.plist --app-icon AppIcon --include-all-app-icons --development-region en --target-device mac --minimum-deployment-target 26.0 --platform macosx >/dev/null
cp app/Info.plist $APP/Contents/Info.plist
cp -R app/*.lproj $APP/Contents/Resources/
codesign --force --sign "$IDENT" --entitlements ext/ext.entitlements --options runtime $EXT
codesign --force --sign "$IDENT" --entitlements app/app.entitlements --options runtime $APP
# Installeur .pkg : installe Mirage.app dans /Applications
rm -rf $OUT/pkgroot; mkdir -p $OUT/pkgroot/Applications; cp -R $APP $OUT/pkgroot/Applications/
pkgbuild --root $OUT/pkgroot --identifier com.pr01ifik.mirage.pkg --version 1.0 --install-location / $OUT/component.pkg >/dev/null
# Wrap it in a distribution package so the installer window shows the app logo
productbuild --distribution pkg/distribution.xml --resources docs --package-path $OUT $OUT/Mirage.pkg >/dev/null
echo "Build OK: $APP and $OUT/Mirage.pkg"
