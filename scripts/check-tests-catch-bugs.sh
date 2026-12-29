#!/bin/bash
# Breaks the analysis on purpose, one change at a time, and reports any change the tests miss.
# Usage: scripts/check-tests-catch-bugs.sh
set -uo pipefail
package="$(cd "$(dirname "$0")/.." && pwd)/Packages/RideAnalysis"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mutations=(
	"Rules.swift|case .legsTooStraight: straightLegsFromSide() + |case .legsTooStraight: "
	"Rules.swift| + straightLegsSquareOn()|"
	"Rules.swift|case .bentAtWaist: bentAtWaist()|case .bentAtWaist: []"
	"Rules.swift|case .staticLegs: staticLegs()|case .staticLegs: []"
	"Rules.swift|case .unevenTurns: unevenTurns()|case .unevenTurns: []"
	"Rules.swift|case .goodLegFlex: goodLegFlex()|case .goodLegFlex: []"
	"Rules.swift|case .evenTurns: evenTurns()|case .evenTurns: []"
	"Rules.swift|case .goodLegFlex: [.staticLegs, .legsTooStraight]|case .goodLegFlex: []"
	"Tuning.swift|straightKnee = 155.0|straightKnee = 90.0"
	"Tuning.swift|straightLegSeconds: TimeInterval = 1|straightLegSeconds: TimeInterval = 0.1"
	"Tuning.swift|straightLegToTorso = 1.5...2.0|straightLegToTorso = 0.5...2.0"
	"Tuning.swift|bentHip = 115.0|bentHip = 40.0"
	"Tuning.swift|waistKnee = 145.0|waistKnee = 60.0"
	"Tuning.swift|staticKneeRange = 10.0|staticKneeRange = 90.0"
	"Tuning.swift|unevenDurationRatio = 1.8|unevenDurationRatio = 9.0"
	"Tuning.swift|unevenLeanDegrees = 12.0|unevenLeanDegrees = 90.0"
	"Tuning.swift|minFindingConfidence = 0.4|minFindingConfidence = 0.0"
	"Tuning.swift|minRiderPixels = 150.0|minRiderPixels = 0.0"
	"Tuning.swift|minVisibleFraction = 0.7|minVisibleFraction = 0.0"
	"Tuning.swift|minFollowedFraction = 0.8|minFollowedFraction = 0.0"
	"Tuning.swift|usableSecondsSlack: TimeInterval = 0.1|usableSecondsSlack: TimeInterval = 9"
	"RiderTracker.swift|rival.cost - best.cost < Tuning.rivalMargin|false"
	"RiderTracker.swift|best.cost <= limit|best.cost <= 100"
	"Tuning.swift|maxSearchGap: TimeInterval = 1|maxSearchGap: TimeInterval = 100"
	"RideAnalyzer.swift|.prefix(3)|.prefix(9)"
)

# Each worker keeps one copy of the package, so later builds are incremental.
prepare() {
	mkdir -p "$1/Sources/RideFixtures" "$1/Tests"
	cp -R "$package/Sources/RideAnalysis" "$1/Sources/"
	cp "$package/Sources/RideFixtures/SyntheticRider.swift" "$1/Sources/RideFixtures/" # The other files need a Mac.
	cp -R "$package/Tests/RideAnalysisTests" "$1/Tests/"
	cat >"$1/Package.swift" <<-'SWIFT'
		// swift-tools-version: 5.10
		import PackageDescription
		let package = Package(name: "Mutant", platforms: [.macOS(.v14)], targets: [
			.target(name: "RideAnalysis"),
			.target(name: "RideFixtures", dependencies: ["RideAnalysis"]),
			.testTarget(name: "RideAnalysisTests", dependencies: ["RideAnalysis", "RideFixtures"]),
		])
	SWIFT
}

try_mutation() {
	local copy="$1" file from to source
	IFS='|' read -r file from to <<<"$2"
	source="$copy/Sources/RideAnalysis/$file"
	if ! FROM="$from" TO="$to" perl -0pi -e 's/\Q$ENV{FROM}\E/$ENV{TO}/ or $missing = 1; END { exit 3 if $missing }' "$source"; then
		echo "NOT APPLIED  $file: $from"
	elif ! swift build --package-path "$copy" --build-tests >"$copy/log" 2>&1; then
		echo "NO BUILD     $file: $from"
		grep -m 3 'error:' "$copy/log" | sed 's/^/             /'
	elif swift test --package-path "$copy" --skip-build >"$copy/log" 2>&1; then
		echo "MISSED       $file: $from -> $to"
	else
		echo "caught       $file: $from -> $to"
	fi
	cp "$package/Sources/RideAnalysis/$file" "$source"
}

workers=6
for ((worker = 0; worker < workers; worker++)); do
	(
		prepare "$work/$worker"
		for ((index = worker; index < ${#mutations[@]}; index += workers)); do
			try_mutation "$work/$worker" "${mutations[$index]}"
		done
	) >"$work/results.$worker" &
done
wait
cat "$work"/results.* | sort
[ "$(cat "$work"/results.* | grep -c '^caught')" -eq "${#mutations[@]}" ]
