#!/bin/bash
# Runs every test on one simulator. Usage: scripts/test.sh [simulator name, default "iPhone 17"]
# Screenshots of every screen are saved in build/screenshots.
set -euo pipefail
cd "$(dirname "$0")/.."
name="${1:-iPhone 17}"
mkdir -p build/screenshots
xcodegen generate --quiet

echo "Checking that the app has no networking code"
if grep -rnE 'URLSession|URLRequest|NWConnection|import (Network|WebKit|CFNetwork|SafariServices)|https?://' \
	App Packages/RideAnalysis/Sources --include='*.swift'; then
	echo "The app must not use the network." >&2
	exit 1
fi

device=$(xcrun simctl list devices available | sed -nE "s/^ *$name \(([0-9A-F-]{36})\).*/\1/p" | tail -1)
[ -n "$device" ] || { echo "No simulator called $name. See: xcrun simctl list devices available" >&2; exit 1; }
xcrun simctl bootstatus "$device" -b >/dev/null
# The photo picker test needs a video in Photos.
if [ -z "$(find "$HOME/Library/Developer/CoreSimulator/Devices/$device/data/Media/DCIM" -iname '*.mov' 2>/dev/null | head -1)" ]; then
	xcrun simctl addmedia "$device" UITests/Fixtures/synthetic-ride.mov
fi

echo "Running the package tests while the app builds"
swift test --package-path Packages/RideAnalysis >build/package-tests.txt 2>&1 &
package=$!
xcode=(-project SNBCoach.xcodeproj -scheme SNBCoach -derivedDataPath build -destination "id=$device" -destination-timeout 300 -quiet)
built=0
xcodebuild build-for-testing "${xcode[@]}" || built=$?
wait "$package" || { cat build/package-tests.txt; exit 1; }
grep 'Executed' build/package-tests.txt | sort -u
[ "$built" = 0 ] || exit "$built"

mkdir -p build/strings # The tool finds texts by the name of the catalog.
cp App/Localizable.xcstrings build/strings/
scripts/update-strings.sh build/strings/Localizable.xcstrings
cmp App/Localizable.xcstrings build/strings/Localizable.xcstrings ||
	{ echo "App/Localizable.xcstrings is out of date. Run scripts/update-strings.sh." >&2; exit 1; }

echo "Running the UI tests"
rm -rf build/ui-tests.xcresult
TEST_RUNNER_SHOTS="$PWD/build/screenshots" xcodebuild test-without-building "${xcode[@]}" \
	-parallel-testing-enabled NO -resultBundlePath build/ui-tests.xcresult
xcrun xcresulttool get test-results summary --path build/ui-tests.xcresult |
	grep -E '"(result|passedTests|failedTests|skippedTests)"'
echo "All tests passed."
