# Re:Body

今日の筋トレに使える時間を、2分・10分・15分以上から選ぶiPhoneアプリです。疲れている日は2分のメニューを提案します。痛みがある日は休むよう案内します。

| 今日のメニュー | サイドプランク | 1週間の記録 |
| --- | --- | --- |
| ![10分で4種目を2周するメニュー](docs/screens/today.png) | ![左右それぞれ20秒の計測画面](docs/screens/timer.png) | ![運動した日と完了した回数を分けて表示](docs/screens/log.png) |

iPhoneシミュレーターで撮影。過去の週にはサンプルの運動記録を使用しています。

| 選んだ時間 | メニュー | 進め方 |
| --- | --- | --- |
| 2分 | 2種目 | 1周 |
| 10分 | 4種目 | 2周 |
| 15分以上 | 4〜5種目 | 3周 |

「今日」で目的と体調を選びます。運動中は手順と回数を1種目ずつ確認し、左右に分けて行うサイドプランクではタイマーを使えます。

- **中断**　「後で続ける」を選ぶか、アプリを閉じると、同じiPhoneで途中の種目から再開できます。サイドプランクは一時停止や中断、アプリを離れた時点の左右と残り秒数も端末に残ります。「再開」を押すまで計測は進みません。
- **完了**　最後の種目で「完了して記録」を押すと、1回分が残ります。途中のメニューを破棄しても、過去の記録は残ります。
- **記録**　週ごとに、運動した日、完了した回数、メニューの所要時間の目安を表示します。

## シミュレーターで試す

1. iOS 17以上のシミュレーターが入ったXcodeで `FutureBody.xcodeproj` を開きます。
2. `FutureBody` スキームとiPhoneのシミュレーターを選び、Runを実行します。署名チームの指定は実機での実行時に必要です。
3. 2分を選び、2番目の種目まで進めて「中断」→「後で続ける」を選びます。
4. アプリを開き直し、「続きから始める」で2番目の種目を完了します。「記録を見る」で、完了したメニューが1件残っていることを確認できます。

Firebaseの設定がない状態で運動の選択、記録、毎日20:50のリマインダーを試せます。コーチのひとことはiOS 26以降で利用できる場合にAppleの端末内モデルで生成し、その他の場合は定型文から選びます。

## 同期と仲間

自分のFirebaseプロジェクトを使う場合は、匿名認証とFirestoreを有効にし、iOS用の設定を `FutureBody/GoogleService-Info.plist` に置きます。このファイルとCLIの接続先を設定する `.firebaserc` はGitの管理対象外です。

- **同期**　匿名アカウントに今日の状態と完了記録を保存します。途中の種目は端末にだけ残り、友達にも共有されません。
- **仲間**　招待コードでつながります。表示名と活動日数を見せるには「活動を友達に共有」をオンにします。サーバー処理にはCloud Functionsを使います。
- **通知**　友達の完了通知にはFCMとAPNsが必要です。自分のリマインダーはiPhoneで予約します。iPhoneの設定で通知をオフにすると、アプリの設定に戻ったときに予約を解除します。再開するには通知を許可して、リマインダーをオンにしてください。

[共有する情報と停止方法](docs/SOCIAL_FEATURE_DESIGN.md) · [プライバシーポリシーの原稿](public/privacy.html)

## テスト

Xcodeで `FutureBodyTests` スキームを選び、Product → Testを実行します。[テスト](FutureBodyTests/WorkoutStoreTests.swift)では、メニューの選択、再起動後の記録、途中からの再開、通知の登録失敗と再試行、削除中の通知キャンセルを扱います。[メニューとタイマーのテスト](FutureBodyTests/TrainingTests.swift)では、周回、残り時間、週の境界も確認します。

Cloud FunctionsはNode.js 22で確認します。Firebase CLIを用意し、リポジトリのルートで次を実行してください。テストはローカルのFirestoreエミュレーターを使います。

```sh
npm --prefix functions ci
npm --prefix functions run lint
firebase emulators:exec --only firestore --project demo-rebody-tests 'npm --prefix functions run test:emulator'
```

## 実装

| 目的 | 読み始めるファイル |
| --- | --- |
| 目的と時間から種目を選ぶ | [Workout.swift](FutureBody/Models/Workout.swift) |
| 途中の種目、タイマー、週の集計を扱う | [Training.swift](FutureBody/Models/Training.swift) |
| 記録を残し、重複を除く | [WorkoutStore.swift](FutureBody/Store/WorkoutStore.swift) |
| 友達の活動を読み出す | [FriendService.swift](FutureBody/Services/FriendService.swift)・[Firestoreのルール](firestore.rules) |
| 招待、集計、通知を処理する | [Cloud Functions](functions/src/index.ts) |
| コーチのひとことを作る | [LocalCoachService.swift](FutureBody/Services/LocalCoachService.swift) |

[設計の背景](docs/PRODUCT_INSIGHTS.md) · [トレーニングの構成](docs/WORKOUT_DESIGN.md) · [配布前の確認](docs/RELEASE_CHECKLIST.md)

運動中に痛みや強い違和感がある場合は中止してください。

フォントは[LINE Seed JP](https://seed.line.me/index_jp.html)（© LY Corporation、SIL Open Font License 1.1）です。アプリ本体のライセンスは未設定です。
