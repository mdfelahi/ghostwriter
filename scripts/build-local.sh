#!/usr/bin/env bash
# Builds Ghostwriter for this Mac, signs it with a local certificate and installs it in /Applications.
#
# Signing every build with the same certificate keeps macOS privacy permissions (Accessibility,
# Screen Recording) across rebuilds: macOS then knows the app by its bundle ID and certificate
# instead of a fingerprint of its code, which changes with every build.
#
# Needs a code-signing certificate in the login keychain, named by SIGNING_IDENTITY
# (default "Ghostwriter Local Signing"). Pass --no-install to only build.
set -euo pipefail

identity=${SIGNING_IDENTITY:-Ghostwriter Local Signing}
root=$(cd "$(dirname "$0")/.." && pwd)
derived="$root/build/DerivedData"
app="$derived/Build/Products/Release/Ghostwriter.app"
install=true
[[ ${1:-} == --no-install ]] && install=false

if ! security find-identity -v -p codesigning | grep -qF "\"$identity\""; then
  echo "No trusted code-signing certificate named \"$identity\" in the keychain." >&2
  exit 1
fi

cd "$root"
xcodegen generate --quiet
xcodebuild -project Ghostwriter.xcodeproj -scheme Ghostwriter -configuration Release \
  -derivedDataPath "$derived" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$identity" DEVELOPMENT_TEAM= \
  OTHER_CODE_SIGN_FLAGS= ENABLE_HARDENED_RUNTIME=NO \
  build -quiet

codesign --verify --deep --strict "$app"
echo "Built $app"
codesign -dr - "$app" 2>&1 | grep designated

if $install; then
  pkill -x Ghostwriter || true
  sleep 1
  rm -rf /Applications/Ghostwriter.app
  ditto "$app" /Applications/Ghostwriter.app
  open /Applications/Ghostwriter.app
  echo "Installed /Applications/Ghostwriter.app"
fi
