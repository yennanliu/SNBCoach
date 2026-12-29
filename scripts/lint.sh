#!/bin/bash
# Checks the style of the Swift code, the scripts and the CI files, and that the app has no networking code.
# Usage: scripts/lint.sh [--fix]   --fix formats the Swift code first. Needs shellcheck and actionlint.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
swift=(App AppTests UITests Packages/RideAnalysis/Package.swift Packages/RideAnalysis/Sources Packages/RideAnalysis/Tests scripts)
failed=0

for tool in shellcheck actionlint; do
	command -v "$tool" >/dev/null || { echo "Install $tool first: brew install $tool" >&2; exit 1; }
done
if [ "${1:-}" = --fix ]; then swift format format --in-place --recursive "${swift[@]}" || failed=1; fi
swift format lint --strict --recursive "${swift[@]}" || failed=1
shellcheck scripts/*.sh || failed=1
actionlint || failed=1
if grep -rnE 'URLSession|URLRequest|NWConnection|import (Network|WebKit|CFNetwork|SafariServices)|https?://' \
	App Packages/RideAnalysis/Sources --include='*.swift'; then
	echo "The app must not use the network." >&2
	failed=1
fi
[ "$failed" = 0 ] && echo "No lint problems."
exit "$failed"
