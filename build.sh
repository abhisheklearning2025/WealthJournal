#!/usr/bin/env bash
# Clean build the Flutter app and install the release APK on the attached device.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_DIR="$SCRIPT_DIR/mobile"

cd "$MOBILE_DIR"

echo "==> Checking for a connected device"
DEVICE_LIST="$(flutter devices)"
if ! grep -qi "android" <<<"$DEVICE_LIST"; then
  echo "No Android device detected. Connect a device (USB debugging enabled) and try again."
  echo "$DEVICE_LIST"
  exit 1
fi

echo "==> Cleaning previous build artifacts"
flutter clean

echo "==> Fetching dependencies"
flutter pub get

echo "==> Building release APK"
flutter build apk --release

echo "==> Installing APK on connected device"
flutter install --release

echo "==> Done. APK at $MOBILE_DIR/build/app/outputs/flutter-apk/app-release.apk"
