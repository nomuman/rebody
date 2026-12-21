# メニューの決まり方

「今日」で選んだ時間と体調から[WorkoutStore](../FutureBody/Store/WorkoutStore.swift)が長さを決めます。時間は目安です。2分経っても種目は自動で切り替わりません。

| 今日の状態 | 選べるメニュー |
| --- | --- |
| 痛みがある | 開始と再開を止める。途中の記録は残す |
| 疲れている | 2分。2種目を1周 |
| それ以外 | 2分、10分（4種目を2周）、15分以上（4〜5種目を3周） |

「見比べる」では、同じ時間で目的を変えるとどの種目になるか分かります。選択すると目的だけを更新します。種目の組み合わせは[WorkoutCatalog](../FutureBody/Models/Workout.swift)から、年初からの日数と完了回数で3通りのうち1つを選びます。

「途中で中断しそう」はヒントに反映します。選んだ時間は変わりません。

## 中断して戻るとき

端末にメニューのID、種目の並び、現在の位置、今回の運動のIDを残します。再開時には同じ種目の並びかどうかと、同じIDですでに完了していないかを確かめます。中断中の目的や時間の変更は、次に始めるメニューから反映されます。

サイドプランクは片側ずつ計測します。アプリを離れると、その側と残り時間を保存して一時停止します。片側が終わったら自分で「反対側を始める」を押します。両側を終える前に次へ進んだり、前の種目に戻ったり、リセットしたりするときは確認を挟みます。

最後の種目で「完了して記録」を押すと、運動1回分が残ります。途中で「後で続ける」を選んだ場合と破棄した場合は、完了回数に含めません。

## 参考資料

- [ACSM 2026 Resistance Training Guidelines](https://acsm.org/resistance-training-guidelines-update-2026/)
- [Resistance Training Proximity-to-Failure Systematic Review and Meta-analysis](https://pmc.ncbi.nlm.nih.gov/articles/PMC9935748/)
- [WHO Guidelines on Physical Activity and Sedentary Behaviour](https://www.who.int/publications/i/item/9789240015128)
