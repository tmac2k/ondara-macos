#!/bin/zsh
# Builds Ondara Menu, installs ~/Applications/OndaraMenu.app, and links the
# CLI at ~/.local/bin/ondara-menu. Build products live outside the repo.
#
# Usage: ./build.sh             release build, install
#        ./build.sh --debug     debug build, install
#        ./build.sh --open      install, restart the running copy
#        ./build.sh --direct    build with swiftc (tools/dev-build.sh) instead of SwiftPM
#        ./build.sh --universal one binary for Apple silicon and Intel (implies --direct)
#        ./build.sh --universal --package   build the public app archive into release/:
#                    notarized with a Developer ID SIGN_IDENTITY, SIGN_TEAM_ID, and
#                    NOTARY_PROFILE; ad hoc signed without them
#        PREFIX=/Applications ./build.sh   install somewhere else
set -euo pipefail
here=${0:A:h}
name="OndaraMenu"
version=$(grep -m1 'static let version' "$here/Sources/OndaraMenu/App/Launcher.swift" | sed -E 's/.*"(.*)".*/\1/')
source "$here/lib/release.sh"
config=release
[[ " $* " == *" --debug "* ]] && config=debug
package=0
identity="${SIGN_IDENTITY:-}"
if [[ " $* " == *" --package "* ]]; then
  package=1
  if [[ " $* " != *" --universal "* || "$config" != release ]]; then
    echo "Packaging needs --universal and a release build." >&2
    exit 1
  fi
  if [[ -n "$identity" ]]; then
    if [[ "$identity" != 'Developer ID Application:'* || ! "${SIGN_TEAM_ID:-}" =~ '^[A-Z0-9]{10}$' || -z "${NOTARY_PROFILE:-}" ]]; then
      echo "A notarized package needs a Developer ID Application SIGN_IDENTITY, SIGN_TEAM_ID, and NOTARY_PROFILE." >&2
      echo "Leave SIGN_IDENTITY unset for an ad hoc signed package." >&2
      exit 1
    fi
  else
    # An ad hoc release: no Apple team, no notarization; install.sh trusts it by its SHA-256.
    identity=-
    SIGN_TEAM_ID=""
  fi
fi

if [[ " $* " == *" --universal "* ]]; then
  arm=$(ARCH=arm64 "$here/tools/dev-build.sh" $config | tail -1)
  intel=$(ARCH=x86_64 "$here/tools/dev-build.sh" $config | tail -1)
  bin="$here/.build/direct/$name-universal"
  lipo -create -output "$bin" "$arm" "$intel"
  echo "universal binary: $(lipo -archs "$bin")"
elif [[ " $* " == *" --direct "* ]]; then
  bin=$("$here/tools/dev-build.sh" $config | tail -1)
else
  scratch="${SCRATCH:-$HOME/Library/Developer/$name/build}"
  swift build -c $config --package-path "$here" --scratch-path "$scratch"
  bin="$scratch/$config/$name"
  [[ -x "$bin" ]] || { echo "build failed"; exit 1; }
  # swift build can report success while an edited file failed to compile.
  stale=$(find "$here/Sources" -name '*.swift' -newer "$bin" | head -1)
  if [[ -n "$stale" ]]; then
    echo "build failed: binary is older than $stale"
    swift build -c $config --package-path "$here" --scratch-path "$scratch" 2>&1 | grep -E "error" | head -20
    exit 1
  fi
fi

# For a local build, use an Apple Development certificate when there is one.
if [[ -z "$identity" ]]; then
  identity=$(security find-identity -v -p codesigning 2>/dev/null | grep -m1 -o '"Apple Development: [^"]*"' | tr -d '"' || true)
fi
[[ -n "$identity" ]] || identity=-

prefix="${PREFIX:-$HOME/Applications}"
installed_app="$prefix/$name.app"
work=$(mktemp -d "${TMPDIR:-/tmp}/ondara-menu-build.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
app="$work/$name.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/$name"
sed -e "s/__BUILD__/$(date +%Y%m%d%H%M)/" -e "s/__VERSION__/$version/" "$here/Info.plist.in" > "$app/Contents/Info.plist"
# The hardened runtime for every release build, ad hoc ones too: without it any
# process of yours could load code into the app. A debug build stays attachable.
sign_options=()
[[ "$config" == debug ]] || sign_options=(--options runtime --entitlements "$here/Release.entitlements")
[[ "$identity" != "Developer ID Application:"* ]] || sign_options+=(--timestamp)
codesign --force --sign "$identity" "${sign_options[@]}" "$app"
codesign --verify --strict "$app"
if [[ "$config" != debug ]] && ! codesign -dv "$app" 2>&1 | grep -q 'flags=.*runtime'; then
  echo "signing failed: the app does not have the hardened runtime" >&2
  exit 1
fi
if ((package)); then
  zip="OndaraMenu-$version-x86_64-arm64.zip"
  lipo "$app/Contents/MacOS/$name" -verify_arch arm64 && lipo "$app/Contents/MacOS/$name" -verify_arch x86_64
  if [[ -n "$SIGN_TEAM_ID" ]]; then
    ditto -c -k --keepParent "$app" "$work/submission.zip"
    xcrun notarytool submit "$work/submission.zip" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
  fi
  verify_release_app "$app" "$SIGN_TEAM_ID"
  ditto -c -k --keepParent "$app" "$work/$zip"
  sum=$(shasum -a 256 "$work/$zip" | cut -d' ' -f1)
  mkdir -p "$here/dist" "$here/release"
  cp "$work/$zip" "$here/dist/$zip"
  cp "$work/$zip" "$here/release/$zip"
  sed -i '' -e "s/^RELEASE_VERSION=.*/RELEASE_VERSION=\"$version\"/" \
    -e "s/^RELEASE_SHA256=.*/RELEASE_SHA256=\"$sum\"/" \
    -e "s/^RELEASE_TEAM_ID=.*/RELEASE_TEAM_ID=\"$SIGN_TEAM_ID\"/" "$here/install.sh"
  echo "packaged $here/release/$zip and updated install.sh"
fi

mkdir -p "$prefix" "$HOME/.local/bin"
rm -rf -- "$installed_app"
mv "$app" "$installed_app"
ln -sf "$installed_app/Contents/MacOS/$name" "$HOME/.local/bin/ondara-menu"
echo "installed $installed_app (signed: $identity)"

if [[ " $* " == *" --open "* ]]; then
  "$HOME/.local/bin/ondara-menu" quit 2>/dev/null || true
  sleep 0.5
  open "$installed_app"
fi
