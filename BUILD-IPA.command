#!/bin/bash
# Build an unsigned physical-device IPA for SideStore/AltStore to re-sign.
set -euo pipefail

project_dir="$(cd "$(dirname "$0")" && pwd)"
output_dir="$project_dir/IPA-Output"
work_dir=""

on_exit() {
    local status="$1"
    if [[ -n "$work_dir" && -d "$work_dir" ]]; then
        /bin/rm -rf "$work_dir"
    fi
    if [[ "$status" -ne 0 ]]; then
        echo
        echo 'The IPA was not created. Check the first error above.'
        echo "If a build started, its log is in: $output_dir/Build-IPA.log"
    fi
    if [[ -t 0 ]]; then
        echo
        read -r -p 'Press Return to close this window. ' _ || true
    fi
}
trap 'on_exit $?' EXIT

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo 'Run BUILD-IPA.command on a Mac with the full Xcode app installed.' >&2
    exit 1
fi

# Prefer the active Xcode. Fall back to the standard app location when only
# Command Line Tools is selected. This changes no system-wide setting.
selected_developer="$(/usr/bin/xcode-select -p 2>/dev/null || true)"
if [[ ! -d "$selected_developer/Platforms/iPhoneOS.platform" && -d /Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if ! /usr/bin/xcodebuild -version; then
    echo 'Install and open the full Xcode app, complete its setup, then try again.' >&2
    exit 1
fi
if ! /usr/bin/xcrun --sdk iphoneos --show-sdk-path >/dev/null; then
    echo 'Install the iOS platform components in Xcode Settings, then try again.' >&2
    exit 1
fi

echo
echo 'Cygne Élégant — build an IPA for SideStore or AltStore Classic'
echo 'This builds locally. It does not sign in, install an app or upload anything.'
echo 'For your existing installation, use the same bundle identifier as in Xcode.'
echo 'Press Return below to keep the identifier currently set in this project.'
bundle_id="${1:-}"
if [[ "$#" -eq 0 && -t 0 ]]; then
    read -r -p 'Existing bundle identifier (optional): ' bundle_id
fi
if [[ -n "$bundle_id" && ! "$bundle_id" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]]; then
    echo 'Use a bundle identifier such as com.yourname.petalstretch.' >&2
    exit 1
fi
mkdir -p "$output_dir"
work_dir="$(mktemp -d "${TMPDIR:-/tmp/}petal-ipa.XXXXXX")"
echo
echo 'Compiling the physical-device Release build. This may take a few minutes…'
build_args=( \
    -project "$project_dir/PetalStretch.xcodeproj" \
    -scheme PetalStretch \
    -configuration Release \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$work_dir/DerivedData" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    'CODE_SIGN_IDENTITY=' )
if [[ -n "$bundle_id" ]]; then build_args+=("PRODUCT_BUNDLE_IDENTIFIER=$bundle_id"); fi
/usr/bin/xcodebuild "${build_args[@]}" build 2>&1 | tee "$output_dir/Build-IPA.log"

app_path="$work_dir/DerivedData/Build/Products/Release-iphoneos/PetalStretch.app"
if [[ ! -d "$app_path" ]]; then
    echo 'Xcode did not produce the expected physical-device app bundle.' >&2
    exit 1
fi
platform="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleSupportedPlatforms:0' "$app_path/Info.plist")"
if [[ "$platform" != 'iPhoneOS' ]]; then
    echo 'The result is not a physical-iPhone build. Packaging stopped.' >&2
    exit 1
fi
executable="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app_path/Info.plist")"
if [[ ! -f "$app_path/$executable" ]]; then
    echo 'The app executable is missing. Packaging stopped.' >&2
    exit 1
fi

mkdir -p "$work_dir/Package/Payload"
/usr/bin/ditto "$app_path" "$work_dir/Package/Payload/PetalStretch.app"
candidate="$work_dir/CygneElegant.ipa"
(
    cd "$work_dir/Package"
    /usr/bin/ditto -c -k --norsrc --noextattr --keepParent Payload "$candidate"
)
/usr/bin/unzip -tq "$candidate"
if ! /usr/bin/unzip -Z1 "$candidate" | /usr/bin/grep -Fx "Payload/PetalStretch.app/$executable" >/dev/null; then
    echo 'IPA layout validation failed. Packaging stopped.' >&2
    exit 1
fi

/bin/mv -f "$candidate" "$output_dir/CygneElegant.ipa"
echo
echo "SUCCESS: $output_dir/CygneElegant.ipa"
echo 'AirDrop it to your iPhone and choose it in SideStore or AltStore Classic.'
echo 'The IPA is unsigned; your sideloading app supplies the signing.'
/usr/bin/open -R "$output_dir/CygneElegant.ipa" || true
