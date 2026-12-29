import Foundation
import RideAnalysis

/// What the app says about each moment.
struct Advice {
    /// One short action, shown on the video.
    let title: String
    let reason: String
    /// Different ways to practise the same thing.
    let drills: [String]

    static func text(for moment: Moment) -> Advice { all[moment.adviceID] ?? fallback }

    /// The same moment always gets the same drill.
    func drill(for moment: Moment) -> String? {
        drills.isEmpty ? nil : drills[Int(moment.peak * 10) % drills.count]
    }

    private static let fallback = Advice(title: String(localized: "看看這個時間點"), reason: "", drills: [])

    private static let all: [String: Advice] = [
        "snowboard.legsTooStraight": Advice(
            title: String(localized: "再蹲低一點，彎曲膝蓋和髖部"),
            reason: String(localized: "腿太直時，雪面的震動會直接傳到上半身，也比較難控制板子。"),
            drills: [
                String(localized: "下一趟先在緩坡直滑，慢慢蹲下再站起，重複五次，記住蹲低時的感覺。"),
                String(localized: "每次進彎前先說「蹲」，讓膝蓋往腳尖的方向彎，再開始轉。"),
            ]
        ),
        "snowboard.bentAtWaist": Advice(
            title: String(localized: "抬起胸口，改用膝蓋往下蹲"),
            reason: String(localized: "只彎腰、腿卻是直的，重心會跑到板子外側，容易失去平衡。"),
            drills: [
                String(localized: "雙手放在膝蓋上方滑一小段，感覺背打直、膝蓋彎，再把手放開。"),
                String(localized: "眼睛看向下一個轉彎的地方，胸口會自然抬起來，再用膝蓋降低高度。"),
            ]
        ),
        "snowboard.staticLegs": Advice(
            title: String(localized: "轉彎時讓膝蓋多一點屈伸"),
            reason: String(localized: "膝蓋整個彎都不動，就很難吸收起伏，也不容易把力量傳到板刃。"),
            drills: [
                String(localized: "換刃時稍微站高，進彎後慢慢蹲低，每個彎都做一次。"),
                String(localized: "在緩坡連續轉彎，邊滑邊數「高、低、高、低」，讓膝蓋跟著動。"),
            ]
        ),
        "snowboard.unevenTurns": Advice(
            title: String(localized: "這一側的轉彎再多練一點"),
            reason: String(localized: "左右兩側的傾斜或時間差很多，代表其中一側比較不穩。"),
            drills: [
                String(localized: "找一段緩坡，先連續練習比較弱的那一側，再把兩側連起來。"),
                String(localized: "每個彎都數到三再換刃，讓左右兩側的時間一樣長。"),
            ]
        ),
        "snowboard.goodLegFlex": Advice(
            title: String(localized: "膝蓋屈伸很明顯"),
            reason: String(localized: "進彎時蹲低、換刃時站高，這樣更能吸收起伏，也更好控制板子。"),
            drills: []
        ),
        "snowboard.evenTurns": Advice(
            title: String(localized: "左右轉彎很平均"),
            reason: String(localized: "兩側的傾斜和時間都很接近，節奏很穩定。"),
            drills: []
        ),
    ]
}

extension Problem {
    var title: String {
        switch self {
        case .refused(.riderTooSmall): String(localized: "人物太小")
        case .refused(.bodyNotVisible): String(localized: "看不清楚腿部")
        case .refused(.riderLost): String(localized: "跟丟滑行者了")
        case .refused(.tooShort): String(localized: "可用的片段太短")
        case .unreadable: String(localized: "無法讀取這支影片")
        case .failed: String(localized: "分析沒有完成")
        }
    }

    var tip: String {
        switch self {
        case .refused(.riderTooSmall): String(localized: "下次靠近一點拍，讓全身占畫面一半以上。")
        case .refused(.bodyNotVisible): String(localized: "拍攝時讓全身入鏡，從頭到腳都不要被擋住。")
        case .refused(.riderLost): String(localized: "選一段滑行者一直在畫面中、旁邊的人比較少的影片。")
        case .refused(.tooShort): String(localized: "選一段滑行者完整出現 5 秒以上的影片。")
        case .unreadable: String(localized: "檔案可能還沒下載完成，或格式不支援。請先確認能在「照片」中播放。")
        case .failed: String(localized: "請再試一次，或換一支影片。")
        }
    }

    var symbol: String {
        switch self {
        case .refused(.riderTooSmall): "arrow.up.left.and.arrow.down.right"
        case .refused(.bodyNotVisible): "figure.stand"
        case .refused(.riderLost): "person.fill.questionmark"
        case .refused(.tooShort): "timer"
        case .unreadable, .failed: "exclamationmark.triangle"
        }
    }
}

extension Rule {
    /// A short name for lists and VoiceOver.
    var label: String {
        switch self {
        case .legsTooStraight: String(localized: "腿太直")
        case .bentAtWaist: String(localized: "彎腰")
        case .staticLegs: String(localized: "膝蓋沒有屈伸")
        case .unevenTurns: String(localized: "左右不平均")
        case .goodLegFlex: String(localized: "屈伸明顯")
        case .evenTurns: String(localized: "左右平均")
        }
    }
}
