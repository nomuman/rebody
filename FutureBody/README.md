# Re:Body のアプリ本体

Xcodeのターゲット名は `FutureBody` です。[起動手順とテスト](../README.md#シミュレーターで試す)はリポジトリのREADMEにあります。

| 確認したいこと | 最初に読むファイル |
| --- | --- |
| 時間と体調でメニューが変わる条件 | [WorkoutStore.swift](Store/WorkoutStore.swift) |
| 種目の順番、手順、回数 | [Workout.swift](Models/Workout.swift) |
| 中断後に再開できる条件 | [Training.swift](Models/Training.swift) |
| メニューの見比べ方 | [MenuPicker.swift](Views/MenuPicker.swift) |
| 端末でのヒント選択 | [LocalCoachService.swift](Services/LocalCoachService.swift) |
| 招待、共有、通知 | [FriendService.swift](Services/FriendService.swift) |
