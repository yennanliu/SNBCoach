# Advice text: pending instructor review

This is a draft. No instructor has checked it. The app does not say so on screen. The text lives in `App/Advice.swift`.

For each row, an instructor should answer: is this right for a beginner or intermediate rider, is anything unsafe, and would you say it differently?

| Rule | Title | Why | Things to try |
| --- | --- | --- | --- |
| `legsTooStraight` | 再蹲低一點，彎曲膝蓋和髖部 | 腿太直時，雪面的震動會直接傳到上半身，也比較難控制板子。 | 1. 下一趟先在緩坡直滑，慢慢蹲下再站起，重複五次，記住蹲低時的感覺。<br>2. 每次進彎前先說「蹲」，讓膝蓋往腳尖的方向彎，再開始轉。 |
| `bentAtWaist` | 抬起胸口，改用膝蓋往下蹲 | 只彎腰、腿卻是直的，重心會跑到板子外側，容易失去平衡。 | 1. 雙手放在膝蓋上方滑一小段，感覺背打直、膝蓋彎，再把手放開。<br>2. 眼睛看向下一個轉彎的地方，胸口會自然抬起來，再用膝蓋降低高度。 |
| `staticLegs` | 轉彎時讓膝蓋多一點屈伸 | 膝蓋整個彎都不動，就很難吸收起伏，也不容易把力量傳到板刃。 | 1. 換刃時稍微站高，進彎後慢慢蹲低，每個彎都做一次。<br>2. 在緩坡連續轉彎，邊滑邊數「高、低、高、低」，讓膝蓋跟著動。 |
| `unevenTurns` | 這一側的轉彎再多練一點 | 左右兩側的傾斜或時間差很多，代表其中一側比較不穩。 | 1. 找一段緩坡，先連續練習比較弱的那一側，再把兩側連起來。<br>2. 每個彎都數到三再換刃，讓左右兩側的時間一樣長。 |
| `goodLegFlex` | 膝蓋屈伸很明顯 | 進彎時蹲低、換刃時站高，這樣更能吸收起伏，也更好控制板子。 | none, this is praise |
| `evenTurns` | 左右轉彎很平均 | 兩側的傾斜和時間都很接近，節奏很穩定。 | none, this is praise |

The thresholds that decide when each one appears are in `Packages/RideAnalysis/Sources/RideAnalysis/Tuning.swift`. They are also starting guesses.
