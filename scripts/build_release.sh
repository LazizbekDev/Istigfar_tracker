#!/usr/bin/env bash
# Builds signed release APKs (one per CPU architecture, for sharing directly)
# and an Android App Bundle (.aab, for Google Play).
# Usage: ./scripts/build_release.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ ! -f android/key.properties ]]; then
  echo "android/key.properties topilmadi — release imzo kaliti yo'q." >&2
  exit 1
fi

flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi
flutter build appbundle --release

VERSION=$(grep '^version:' pubspec.yaml | awk '{print $2}' | cut -d+ -f1)
OUT="dist/istigfar-$VERSION"
rm -rf "$OUT" && mkdir -p "$OUT"
for abi in arm64-v8a armeabi-v7a x86_64; do
  cp "build/app/outputs/flutter-apk/app-$abi-release.apk" "$OUT/Istigfar-$VERSION-$abi.apk"
done
cp build/app/outputs/bundle/release/app-release.aab "$OUT/Istigfar-$VERSION.aab"
echo
echo "Tayyor: $OUT"
ls -lh "$OUT"
