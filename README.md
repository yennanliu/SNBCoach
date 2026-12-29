# SNBCoach

[繁體中文](README.zh-TW.md) · [Website](https://yennj12.js.org/SNBCoach/en/)

[![CI](https://github.com/yennanliu/SNBCoach/actions/workflows/ci.yml/badge.svg)](https://github.com/yennanliu/SNBCoach/actions/workflows/ci.yml)

An iPhone app that looks at a video of one snowboard run and shows what to change on the next one. Everything happens on the phone: there is no server, no account and no network use.

The specification is in [issue #2](https://github.com/yennanliu/SNBCoach/issues/2) (English) and [issue #3](https://github.com/yennanliu/SNBCoach/issues/3) (繁體中文).

> The advice text is a draft, **pending instructor review**. Accuracy on real footage has not been measured yet.

## Run the app

You need a Mac with Xcode (tested with 27.2), an iPhone simulator called "iPhone 17", and [xcodegen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
git clone https://github.com/yennanliu/SNBCoach.git
cd SNBCoach
xcodegen generate
xcrun simctl bootstatus "iPhone 17" -b
xcodebuild build -project SNBCoach.xcodeproj -scheme SNBCoach \
  -destination "platform=iOS Simulator,name=iPhone 17" -derivedDataPath build
xcrun simctl install "iPhone 17" build/Build/Products/Debug-iphonesimulator/SNBCoach.app
xcrun simctl launch "iPhone 17" com.yennanliu.SNBCoach
open -a DeviceHub   # "Simulator" before Xcode 27
```

**Apple Vision does not work in the simulator**, so there the app says it cannot analyse the video. To analyse a real video, run the app on an iPhone: open `SNBCoach.xcodeproj`, choose your team under Signing, and press Run. Or use the Mac tool below.

## Run the tests

```sh
scripts/lint.sh        # style of the code, scripts and CI files (brew install shellcheck actionlint)
scripts/test.sh        # everything below
scripts/test.sh unit   # the package tests and the app's unit tests, about a minute
scripts/test.sh e2e    # the UI tests on one simulator, about 6 minutes
```

`scripts/lint.sh --fix` formats the Swift code. CI runs lint, unit tests and E2E tests as separate jobs on every pull request.

The UI tests save screenshots in `build/screenshots`. They use a drawn rider and its exact joints instead of Apple Vision. One test shows a real video and is skipped unless you provide one; see `UITests/RealVideoUITests.swift`.

`scripts/check-tests-catch-bugs.sh` breaks the analysis code in 25 ways and checks that a test fails each time.

## Analyse a video on the Mac

`ride-tool` runs the same code as the app, with Apple Vision:

```sh
swift run --package-path Packages/RideAnalysis ride-tool analyze ride.mov --out result
```

It writes `clip.mov`, `result.json` (joints and findings) and `annotated.mov`.

## Where things are

| Folder | What it holds |
| --- | --- |
| `App` | The SwiftUI app |
| `Packages/RideAnalysis/Sources/RideAnalysis` | The analysis: smoothing, turns, quality checks, rules and ranking. No video code. |
| `Packages/RideAnalysis/Sources/RideVideo` | Reading video and running Apple Vision |
| `Packages/RideAnalysis/Sources/ride-tool` | The Mac tool |
| `AppTests` | Unit tests of the app: saving rides, trimming, choosing the rider and the advice |
| `UITests` | UI tests and the drawn videos they use |
| `site` | The website, published to GitHub Pages on every push to `main` |
| `docs`, `DECISIONS.md` | Choices made, the work log, the advice text for review and the [acceptance report](docs/verification.md) |

After changing any text in the app, build it and run `scripts/update-strings.sh`.
