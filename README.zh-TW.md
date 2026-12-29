# SNBCoach 滑行分析

[English](README.md) · [網站](https://yennj12.js.org/SNBCoach/)

[![CI](https://github.com/yennanliu/SNBCoach/actions/workflows/ci.yml/badge.svg)](https://github.com/yennanliu/SNBCoach/actions/workflows/ci.yml)

這是一款 iPhone App。選一段單板滑行影片，它會告訴你下一趟可以改哪裡。所有分析都在手機上完成：沒有伺服器、不用註冊，也不需要網路。

規格請見 [issue #3](https://github.com/yennanliu/SNBCoach/issues/3)（繁體中文）與 [issue #2](https://github.com/yennanliu/SNBCoach/issues/2)（英文）。

> 建議內容是草稿，**尚待教練審閱**。真實影片的準確度也還沒有測量。

## 執行 App

你需要一台裝有 Xcode 的 Mac（已用 27.2 測試）、名稱為「iPhone 17」的模擬器，以及 [xcodegen](https://github.com/yonaskolb/XcodeGen)（`brew install xcodegen`）。

```sh
git clone https://github.com/yennanliu/SNBCoach.git
cd SNBCoach
xcodegen generate
xcrun simctl bootstatus "iPhone 17" -b
xcodebuild build -project SNBCoach.xcodeproj -scheme SNBCoach \
  -destination "platform=iOS Simulator,name=iPhone 17" -derivedDataPath build
xcrun simctl install "iPhone 17" build/Build/Products/Debug-iphonesimulator/SNBCoach.app
xcrun simctl launch "iPhone 17" com.yennanliu.SNBCoach
open -a DeviceHub   # Xcode 27 之前叫 "Simulator"
```

**Apple Vision 無法在模擬器中運作**，所以模擬器上的 App 會顯示無法分析這支影片。要分析真實影片，請在 iPhone 上執行：打開 `SNBCoach.xcodeproj`，在 Signing 選擇你的 Team，再按 Run。也可以使用下面的 Mac 工具。

## 執行測試

```sh
scripts/lint.sh        # 檢查程式、腳本和 CI 檔案的格式（brew install shellcheck actionlint）
scripts/test.sh        # 執行下面全部測試
scripts/test.sh unit   # 套件測試和 App 單元測試，約一分鐘
scripts/test.sh e2e    # 用一台模擬器跑 UI 測試，約 6 分鐘
```

`scripts/lint.sh --fix` 會自動整理 Swift 程式的格式。每個 PR 都會在 CI 分別執行 lint、單元測試和 E2E 測試。

UI 測試會把截圖存到 `build/screenshots`，並使用繪製的滑行者和已知的關節位置，不使用 Apple Vision。其中一項測試需要真實影片，沒有提供時會略過，請見 `UITests/RealVideoUITests.swift`。

`scripts/check-tests-catch-bugs.sh` 會故意用 25 種方式改壞分析程式，確認每次都有測試失敗。

## 在 Mac 上分析影片

`ride-tool` 執行的程式和 App 相同，並使用 Apple Vision：

```sh
swift run --package-path Packages/RideAnalysis ride-tool analyze ride.mov --out result
```

它會輸出 `clip.mov`、`result.json`（關節和分析結果）與 `annotated.mov`（畫上骨架的影片）。

## 專案結構

| 資料夾 | 內容 |
| --- | --- |
| `App` | SwiftUI App |
| `Packages/RideAnalysis/Sources/RideAnalysis` | 分析邏輯：平滑、轉彎切分、品質檢查、規則與排序，不含影片程式 |
| `Packages/RideAnalysis/Sources/RideVideo` | 讀取影片並執行 Apple Vision |
| `Packages/RideAnalysis/Sources/ride-tool` | Mac 工具 |
| `AppTests` | App 的單元測試：儲存滑行、剪裁片段、選擇滑行者和建議內容 |
| `UITests` | UI 測試和測試用的繪製影片 |
| `site` | 介紹網站，每次推送到 `main` 時發布到 GitHub Pages |
| `docs`、`DECISIONS.md` | 各項決定、工作紀錄、待審閱的建議內容，以及[驗收報告](docs/verification.md)（英文） |

修改 App 裡的文字後，請先建置，再執行 `scripts/update-strings.sh`。
