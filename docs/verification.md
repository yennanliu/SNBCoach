# Verification of v1

Checks against section 12 of [issue #2](https://github.com/yennanliu/SNBCoach/issues/2), run on 2026-12-29 with Xcode 27.2, an iPhone 17 simulator (iOS 27.2) and a Mac.

- **VERIFIED**: a check ran and passed. The evidence says where.
- **NOT VERIFIED**: not checked, or only partly.
- **NEEDS HUMAN**: needs people, footage or a phone that were not available.

**Two limits apply to everything below.** Apple Vision does not work in the simulator (`com.apple.Vision Code=9`), so the UI tests use recorded joints, and real Vision was only run on the Mac. The app has not been run on a real iPhone.

## Easy to use

| Criterion | Status | Evidence |
| --- | --- | --- |
| Starting an analysis takes 3 taps | VERIFIED | `PickerUITests` uses the real photo picker: 分析一段滑行, the video, 開始分析. No sport to choose in v1. The picker showed no confirm button. |
| 4 of 5 new users finish without help | NEEDS HUMAN | |
| A disabled button always shows why | VERIFIED | `testAButtonThatIsDisabledSaysWhy` (nobody found, video too short), `testAFailedSearchIsNotReportedAsAnEmptySlope` and `testAsksAgainWhenTheChosenRiderIsGone`. Only the brief "still looking" message has no test. |

## Works well

| Criterion | Status | Evidence |
| --- | --- | --- |
| Instructor agrees with 80% of findings and strengths | NEEDS HUMAN | The thresholds and the advice text are unreviewed drafts. See [advice.md](advice.md). |
| No finding on the wrong person | NOT VERIFIED | `TrackingTests` cover drawn riders who cross, disappear and are replaced. This needs real clips with several people. |
| 90% of unusable clips refused with the right reason | NOT VERIFIED | Every refusal code has a test that fires and one that does not. The rate needs the 30-clip study. |
| A 15 s clip finishes within 30 s on the oldest iPhone | NEEDS HUMAN | On the Mac, a 12 s clip takes about 5 s. That says nothing about an old iPhone. |
| Skeleton within 1 analysed frame (50 ms) at 0.5× and 1× | VERIFIED in the simulator | `SyncUITests` measures pixels on screen. In 96 samples the skeleton was on the right picture or one video frame late, 40 ms at most. |
| Same clip, range and rider give the same result | VERIFIED on the Mac | `RuleTests` for the analysis. With real Vision on the Mac, two runs gave identical files. |
| Works in airplane mode | NOT VERIFIED | Not tried with the network off. The app has no networking code: `scripts/test.sh` searches the source, and the Release build contains no network calls. |
| Deleting a ride removes all its files | VERIFIED | Three UI tests read the disk after deleting from the result, from the list and from a reopened ride during playback. |

## Other checks

| Check | Result |
| --- | --- |
| Clean clone, README commands | Builds, installs and launches |
| All tests | `scripts/test.sh` in a clean clone of `1542e5f`: 45 package tests and 24 UI tests pass. One UI test is skipped, because it needs a real video. |
| Deliberate bugs in the analysis | 25 of 25 caught by `scripts/check-tests-catch-bugs.sh` |
| Test hooks in the Release build | None found |
| Accessibility | Apple's audit passes on Home, Setup, Result and the list. Accepted exceptions are listed in `AccessibilityUITests`. VoiceOver itself was not tried by a person. |
| Screens in light, dark and the largest text | Compared with sections 4 and 5 by eye. See below. |

## Real footage

One openly licensed clip ("Snowboarding-hakubagoryu-april2018", Wikimedia Commons, CC BY-SA 4.0) was enlarged from 540p to 1080p and run through the Mac tool. The clip is not in this repository. **This is one clip, not an accuracy result.**

- The rider was followed in all 240 frames, and `legsTooStraight` agrees with what the frames show.
- That 12 s part was chosen by hand. For the 24 s video, the tool suggests 8 to 23 s by itself. There it followed the rider in 298 of 300 frames and found nothing to say.
- Different encodings of the same 12 s end the finding at 5.2 s or at 7.2 s, with the same strongest moment. The end of a range is sensitive to small differences.
- The original 540p clip is refused as `riderTooSmall`. Another clip is refused as `riderLost`.

## Known gaps

- The Home sample is a drawing labelled 示意圖. The issue asks for our own footage.
- iOS 17 was not tested, because no iOS 17 simulator was installed. The app is built for iOS 17 and later.
- Leaving during the analysis and returning is tested. Leaving during setup is not, and neither is iCloud download progress.
- Slow-motion video and video with a variable frame rate were not tested.

## Screens

The rider in these pictures is drawn, not filmed.

![Light](screenshots/light.png)
![Dark](screenshots/dark.png)
![Largest text](screenshots/largest-text.png)
![Photo picker, two people and problems](screenshots/problems.png)
![Two people and problems, dark](screenshots/problems-dark.png)
