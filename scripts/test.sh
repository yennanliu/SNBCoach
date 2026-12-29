#!/bin/bash
# Builds the app and runs its tests on one simulator.
# Usage: scripts/test.sh [all|unit|e2e] [simulator name, default "iPhone 17"]
#   unit  the package tests, the app's unit tests and the check that the text catalog is up to date
#   e2e   the UI tests. Screenshots of every screen are saved in build/screenshots.
set -euo pipefail
cd "$(dirname "$0")/.."
part="${1:-all}"
name="${2:-iPhone 17}"
case "$part" in all | unit | e2e) ;; *) sed -n '3,5s/^# //p' "$0" >&2; exit 2 ;; esac
mkdir -p build/screenshots
xcodegen generate --quiet

device=$(xcrun simctl list devices available | sed -nE "s/^ *$name \(([0-9A-F-]{36})\).*/\1/p" | tail -1)
[ -n "$device" ] || { echo "No simulator called $name. See: xcrun simctl list devices available" >&2; exit 1; }
xcode=(-project SNBCoach.xcodeproj -scheme SNBCoach -derivedDataPath build -destination "id=$device" -destination-timeout 300 -quiet)

# Usage: run_tests <test target> <name of the result in build/>
run_tests() {
	local failed=0
	rm -rf "build/$2.xcresult"
	TEST_RUNNER_SHOTS="$PWD/build/screenshots" xcodebuild test-without-building "${xcode[@]}" \
		"-only-testing:$1" -parallel-testing-enabled NO -resultBundlePath "build/$2.xcresult" || failed=$?
	xcrun xcresulttool get test-results summary --path "build/$2.xcresult" |
		grep -E '"(result|passedTests|failedTests|skippedTests)"' || true
	return "$failed"
}

xcrun simctl bootstatus "$device" -b >/dev/null
package=
if [ "$part" != e2e ]; then
	echo "Running the package tests while the app builds"
	swift test --package-path Packages/RideAnalysis >build/package-tests.txt 2>&1 &
	package=$!
fi
built=0
xcodebuild build-for-testing "${xcode[@]}" || built=$?
if [ -n "$package" ]; then
	wait "$package" || { cat build/package-tests.txt; exit 1; }
	grep 'Executed' build/package-tests.txt | sort -u
fi
[ "$built" = 0 ] || exit "$built"

if [ "$part" != e2e ]; then
	mkdir -p build/strings # The tool finds texts by the name of the catalog.
	cp App/Localizable.xcstrings build/strings/
	scripts/update-strings.sh build/strings/Localizable.xcstrings
	cmp App/Localizable.xcstrings build/strings/Localizable.xcstrings ||
		{ echo "App/Localizable.xcstrings is out of date. Run scripts/update-strings.sh." >&2; exit 1; }
	echo "Running the app's unit tests"
	run_tests SNBCoachTests unit-tests
fi
if [ "$part" != unit ]; then
	# The photo picker test needs a video in Photos.
	if [ -z "$(find "$HOME/Library/Developer/CoreSimulator/Devices/$device/data/Media/DCIM" -iname '*.mov' 2>/dev/null | head -1)" ]; then
		xcrun simctl addmedia "$device" UITests/Fixtures/synthetic-ride.mov
	fi
	echo "Running the UI tests"
	run_tests SNBCoachUITests ui-tests
fi
echo "All tests passed."
