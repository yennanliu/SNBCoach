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
| Joints are smoothed with neighbours on both sides instead of a live filter. | The clip is already recorded, so there is no reason to accept delay in the skeleton. |
| When two people are equally likely to be the rider, the app leaves a gap. | A gap is better than advice about a stranger. |
| Ski rules are not written. `Sport.ski` exists and enables no rules. | Snowboard comes first. |

## Code

| Decision | Why |
| --- | --- |
| The package has a second library, `RideVideo`, for Vision and AVFoundation. | The Mac tool and the app run the same code, so testing the tool tests the app's pipeline. `RideAnalysis` stays free of video code. |
| `project.yml` is committed and `SNBCoach.xcodeproj` is not. | The project file is generated, so there is one source of truth. |
| Every threshold is in `Tuning.swift`. | An instructor's review will change them. |
