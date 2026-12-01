#!/usr/bin/env bash
# Compila el módulo web a dist/nexus-payments.js (+ los tipos TypeScript).
# Uso (desde cualquier carpeta):  nexus_payments_web/tool/build.sh
#
# Usa `fvm` si está instalado (desarrollo); si no, `flutter`/`dart` del PATH
# (GitHub Actions).
set -euo pipefail

cd "$(dirname "$0")/.."

if command -v fvm >/dev/null 2>&1; then
  FLUTTER="fvm flutter"
  DART="fvm dart"
else
  FLUTTER="flutter"
  DART="dart"
fi

# La versión del SDK (pubspec.yaml de la raíz) viaja dentro del .js.
VERSION=$(sed -n 's/^version: *//p' ../pubspec.yaml | head -1)

rm -rf dist
$FLUTTER pub get
$DART analyze
$DART compile js -O2 --no-source-maps \
  -DNEXUS_SDK_VERSION="$VERSION" \
  -o dist/nexus-payments.js web/main.dart
rm -f dist/nexus-payments.js.deps
cp nexus-payments.d.ts dist/

# Paquete npm (@patio-delivery/nexus-payments) con la misma versión del SDK.
cp dist/nexus-payments.js dist/nexus-payments.d.ts npm/
(cd npm && npm version "$VERSION" --no-git-tag-version --allow-same-version >/dev/null && rm -f ./*.tgz && npm pack --silent >/dev/null)

echo
echo "Listo: $(pwd)/dist/nexus-payments.js v$VERSION ($(du -h dist/nexus-payments.js | cut -f1))"
echo "Paquete npm: $(ls "$(pwd)"/npm/*.tgz)"
