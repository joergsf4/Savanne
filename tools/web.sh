#!/bin/bash
# Baut die Browser-Version und legt sie auf den Zweig gh-pages (GitHub Pages).
# Ohne "hoch" wird nur nach out/web gebaut.
set -e
cd "$(dirname "$0")/.."
rm -rf out/web && mkdir -p out/web
godot --headless --path . --export-release Web out/web/index.html </dev/null
test -s out/web/index.wasm && test -s out/web/index.pck
touch out/web/.nojekyll
[ "$1" = "hoch" ] || exit 0
url=$(git remote get-url origin)
name=$(git config user.name); mail=$(git config user.email)
stand=$(git rev-parse --short HEAD)
tmp=$(mktemp -d)
cp -R out/web/. "$tmp"
cd "$tmp"
git init -q -b gh-pages
git add -A
git -c user.name="$name" -c user.email="$mail" commit -q -m "Browser-Version aus $stand"
# Der Zweig enthält nur die fertige Version, deshalb immer ein einzelner Commit
git push -q --force "$url" gh-pages
rm -rf "$tmp"
