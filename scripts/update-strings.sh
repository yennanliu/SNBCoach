#!/bin/bash
# Collects every text in the app into App/Localizable.xcstrings. Needs a finished build in build/.
# Usage: scripts/update-strings.sh [catalog to write, default App/Localizable.xcstrings]
set -euo pipefail
cd "$(dirname "$0")/.."
found=()
while IFS= read -r file; do found+=(--stringsdata "$file"); done < <(
	find build/Build/Intermediates.noindex/SNBCoach.build/*/SNBCoach.build -name '*.stringsdata'
)
xcrun xcstringstool sync "${1:-App/Localizable.xcstrings}" "${found[@]}"
