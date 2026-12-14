#!/usr/bin/env bash
# Generates the android/ folder and applies the two manifest settings the app needs.
# Run from mobile/:  bash tool/setup_android.sh
set -euo pipefail
flutter create --platforms=android --org org.hewcompanion --project-name hew_companion .

MAIN=android/app/src/main/AndroidManifest.xml
DEBUG=android/app/src/debug/AndroidManifest.xml

# Release builds need INTERNET to sync (Flutter only adds it to debug/profile).
grep -q 'android.permission.INTERNET' "$MAIN" || \
  perl -0pi -e 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$MAIN"

# Debug builds may talk to a local http:// server (emulator: http://10.0.2.2:8000).
# Release builds keep Android's default of HTTPS only.
grep -q 'usesCleartextTraffic' "$DEBUG" || \
  perl -0pi -e 's#</manifest>#    <application android:usesCleartextTraffic="true"/>\n</manifest>#' "$DEBUG"
echo "android/ ready"
