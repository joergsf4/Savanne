#!/bin/bash
# Baut die Versionen für macOS (Apple und Intel) und Windows (64 Bit) nach out/nativ, je als Zip.
set -e
cd "$(dirname "$0")/.."
rm -rf out/nativ && mkdir -p out/nativ/win
godot --headless --path . --export-release macOS out/nativ/HeartOfAfrica-macOS.zip </dev/null
godot --headless --path . --export-release Windows out/nativ/win/HeartOfAfrica.exe </dev/null
test -s out/nativ/HeartOfAfrica-macOS.zip && test -s out/nativ/win/HeartOfAfrica.exe
(cd out/nativ/win && zip -q -9 ../HeartOfAfrica-Windows.zip ./*)
ls -lh out/nativ/*.zip
