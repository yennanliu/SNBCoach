# Decisions

Choices made while building v1 of [issue #2](https://github.com/yennanliu/SNBCoach/issues/2). Each one can be changed later. The timeline of the work is in [docs/run-log.tsv](docs/run-log.tsv).

## Analysis

| Decision | Why |
| --- | --- |
| "Camera view" means which side of the rider's **body** faces the camera, not the direction of travel. It is judged for every frame. | A snowboarder stands sideways and rotates during a turn. A knee angle is only readable when the body is side-on. One label for a whole clip would switch off most rules on most clips. The saved ride still has one main view. |
| Uneven turns need at least two visible turns to each side, instead of a front or back view. | The lean only shows when the camera looks along the run, so seeing it change sides is the evidence we need. |
| Straight legs must last 1 second. The issue sets 0.3 seconds as the minimum for any finding. | Riders extend for a moment between turns. That is good technique, not a fault. |
| From the front or back, straight legs also need a leg-to-torso ratio of at least 1.5. | A rider who stays low for the whole clip is always "near their tallest". Without this check they would be told to bend more. |
| Each rule appears once, at its strongest moment. Repeats raise its rank. | Three markers for the same advice would hide the other advice. |
| Straight legs from the front stay enabled, with lower confidence. | On one real clip, the leg-to-torso ratio of visibly straight legs was 1.29 to 1.57, so the 1.5 cutoff misses many cases. It gave no false finding. The 30-clip study decides whether to keep it. |
| `staticLegs` only looks at turns that are complete in the clip. | On a real clip, the last 0.8 seconds of a cut-off turn gave a false finding. |
| After 1 second without the rider, only someone very close to where they were counts as the rider. | A bystander who passes the same spot later must not be followed. |
| Joints are smoothed with neighbours on both sides instead of a live filter. | The clip is already recorded, so there is no reason to accept delay in the skeleton. |
| When two people are equally likely to be the rider, the app leaves a gap. | A gap is better than advice about a stranger. |
| Ski rules are not written. `Sport.ski` exists and enables no rules. | Snowboard comes first. |
| The quality gate runs after all frames are read. The issue says to stop early. | The gate uses shares of the whole clip. Stopping early would save time only on clips that are refused. |
| The gate's rider height is the longer side of the box around the joints, and leg visibility counts only the frames where the rider was followed. | A crouching or leaning rider is not further away. Frames without the rider are already covered by `riderLost`. |

## Code

| Decision | Why |
| --- | --- |
| The package has a second library, `RideVideo`, for Vision and AVFoundation. | The Mac tool and the app run the same code, so testing the tool tests the app's pipeline. `RideAnalysis` stays free of video code. |
| `project.yml` is committed and `SNBCoach.xcodeproj` is not. | The project file is generated, so there is one source of truth. |
| The main thresholds are in `Tuning.swift`. A few small ones, such as how severity is scaled, stay next to the code that uses them. | An instructor's review will change them. |
| The skeleton follows the time of the picture on screen, not the player's clock. | The player's clock moves on while a picture stands still, which alone caused up to 33 ms of error. |

## App

| Decision | Why |
| --- | --- |
| The sport choice is hidden and every ride is saved as snowboard. | Settled in the task. |
| The Home sample is a drawing labelled 示意圖. | We have no footage of our own that we may publish. Replace `SampleView` when we do. |
| The trim bar cannot select less than 5 or more than 20 seconds. | The issue asks for the message 請選取 5–20 秒. A range that is always valid needs no message. |
| Once someone picks a rider, trimming never switches to another person. If the app cannot find that person at the new start, it asks again. | Advice about a stranger is worse than one more tap. |
| A video that Vision cannot process gets its own message on Setup. | It first looked the same as an empty slope, which would send people looking for a better range. |
| Each finding shows one drill, chosen by its time in the clip. | The result stays the same every time a ride is opened. |
| Saved clips are included in the phone's normal iCloud backup. | This is the iOS default and people expect their rides back on a new phone. It is a backup by iOS, not a network call by the app. |
| Text drawn on the video stops growing at a set size. | At the largest size it would cover the rider. The card below shows the same words and grows fully. |
| When a ride has only strengths, the app shows them without saying that nothing needs changing. | The issue asks for a message when no rule passes. Praise already answers the question. |
| Strength cards have no drill. | There is nothing to correct. |
| The trim bar and the outline around the rider are also yellow. | Both mark what will be analysed, and iOS uses yellow for trimming. |
| The app name is set in `project.yml`, not in the String Catalog. | Only one language exists. |

## Tests

| Decision | Why |
| --- | --- |
| UI tests use recorded joints instead of Apple Vision. | Vision fails in the simulator with `com.apple.Vision Code=9 "Unable to setup request"`. The Mac tool runs the same code with real Vision. |
| Debug builds read `RIDE_ROOT`, `RIDE_VIDEO`, `RIDE_POSES`, `RIDE_BYSTANDER` and `RIDE_DARK`. | UI tests need fixed input and must read the app's files. This code is not in release builds. |
| UI tests run on one simulator at a time. | Three at once overloaded the Mac and made timing tests fail. |

## CI and website

| Decision | Why |
| --- | --- |
| CI runs on GitHub's standard `macos-26` runner with Xcode 26.6. | The `xcode-27` runner was never assigned to the test job, twice in a row. It also shows that the app builds with an older Xcode. |
| Lint, unit tests, E2E tests and the deliberate-bug check are separate CI jobs. | They run at the same time, and the name of the job says what broke. |
| Lint and the deliberate-bug check run on Linux. | They need no Mac, and GitHub cancels jobs that wait 15 minutes for one of its scarce Mac runners. |
| Swift style is checked by `swift format`, with 4 spaces and lines of up to 140 characters. | It comes with Xcode, so there is nothing to install. The settings match how the code was already written. |
| The app's unit tests use real files, a real database and small drawn videos. | Losing or leaking a ride's files is what can go wrong here, and stand-ins would hide it. |
| CI skips changes that only touch documents or the site. | They cannot break the app, and a full run takes several minutes. |
| The site is plain HTML in `site/`, with no build step, trackers or outside requests. | Two short pages do not need more. |
| The site says that the app is not on the App Store and that accuracy is unmeasured. | Both are true, and visitors would otherwise assume the opposite. |
