# Re:Body

Re:Bodyは自宅での筋トレを記録するiPhoneアプリです。2分あれば2種目を1周。途中で呼ばれたら、今の種目を残してあとで再開できます。

| 今日のメニュー | サイドプランク | 1週間の記録 |
| --- | --- | --- |
| ![最初の種目と回数、目的別に見比べるボタン](docs/screens/today.png) | ![左右それぞれ20秒の計測画面](docs/screens/timer.png) | ![運動した日と完了した回数を分けて表示](docs/screens/log.png) |

iPhoneシミュレーターで撮影。記録の例は「胸と腕」の2分メニューを1回終えたときのものです。

| 選んだ時間 | メニュー | 進め方 |
| --- | --- | --- |
| 2分 | 2種目 | 1周 |
| 10分 | 4種目 | 2周 |
| 15分以上 | 4〜5種目 | 3周 |

「今日」で時間を選び、「見比べる」で4つの目的からメニューを選びます。「疲れている」を選んだ日は2分に絞り、「痛みがある」を選んだ日は開始と再開を止めます。

- **中断**　「後で続ける」を選ぶか、アプリを閉じると、同じiPhoneで途中の種目から再開できます。
- **計測**　サイドプランクは片側ずつ計ります。計測の途中で前後の種目に移ったりリセットしたりするときは、確認が出ます。「計測に戻る」を選ぶと残り秒数が保たれ、「再開」を押すまで進みません。
- **完了**　最後の種目で「完了して記録」を押すと、1回分が残ります。途中のメニューを破棄しても、過去の記録は残ります。
- **記録**　週ごとに、運動した日、完了した回数、メニューの所要時間の目安を表示します。

## シミュレーターで試す

1. iOS 17以上のシミュレーターが入ったXcodeで `FutureBody.xcodeproj` を開きます。
2. `FutureBody` スキームとiPhoneのシミュレーターを選び、Runを実行します。署名チームの指定は実機での実行時に必要です。
3. 2分を選び、2番目の種目まで進めて「中断」→「後で続ける」を選びます。
4. アプリを開き直し、「続きから始める」で2番目の種目を完了します。「記録を見る」で、完了したメニューが1件残っていることを確認できます。

Firebaseの設定がない場合は「今日」と「記録」の2画面です。毎日20:50のリマインダーも使えます。「ヒント」を開くと、種目のコツや中断の手順を確認できます。[ヒントの選び方](docs/AI_ARCHITECTURE.md)

## 紹介ページでメニューを試す

リポジトリをダウンロードして展開し、[public/index.html](public/index.html) をブラウザで開くと、3つの時間と4つの目的を選べます。「お腹まわり」の2分で「デッドバグ」を開き、10分に替えてみてください。手順は開いたまま、左右6回が8回に変わります。このページには運動記録を保存しません。

「続きからのメモを作る」で、次にやる種目を選んでください。2周目の3種目目なら「2.3」。ここから先だけをチェック欄付きのテキストにできます。メニューを見比べても、再読み込みするまではそれぞれの位置を覚えています。終えた行を上から順に `[x]` にしたら、次回は「メモから再開」で同じファイルを開いてください。飛び飛びのチェックや種目・回数の書き換えがあると、位置を変えずにお知らせします。

**Try the pocket list in English.** Open [public/index.html](public/index.html) from the downloaded repository. Choose 10分 for ten minutes and select **Pocket list**. Switch to English if needed. Pick the next move, even halfway through a round. Save the remaining list to take it offline. Mark completed rows `[x]` from the top, then use **Resume a pocket list** after reloading. The file stays on your device. No workout log or timer.

アプリ側の種目を変更したら、次の手順で例を更新します。

```sh
mkdir -p .build
swiftc FutureBody/Models/Workout.swift Scripts/ExportMenus.swift -o .build/export-menus
.build/export-menus > public/examples.js
```

## 同期と仲間

自分のFirebaseプロジェクトを使う場合は、匿名認証とFirestoreを有効にし、iOS用の設定を `FutureBody/GoogleService-Info.plist` に置きます。このファイルとCLIの接続先を設定する `.firebaserc` はGitの管理対象外です。

- **同期**　匿名アカウントに今日の状態と完了記録を保存します。途中の種目は端末にだけ残り、友達にも共有されません。
- **仲間**　Firebaseの設定があるときだけ表示します。8文字の招待コードでつながります。表示名と活動日数を見せるには「活動を友達に共有」をオンにします。サーバー処理にはCloud Functionsを使います。
- **通知**　友達の完了通知にはFCMとAPNsが必要です。自分のリマインダーはiPhoneで予約します。iPhoneの設定で通知をオフにすると、アプリの設定に戻ったときに予約を解除します。再開するには通知を許可して、リマインダーをオンにしてください。

[共有する情報と停止方法](docs/SOCIAL_FEATURE_DESIGN.md) · [プライバシーポリシーの原稿](public/privacy.html)

## テスト

紹介ページは Node.js と Playwright の Chromium がある環境で `node --test Scripts/check-menu.cjs` を実行し、時間や目的を変えたときの手順と回数を確認できます。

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
| ヒントを選ぶ | [LocalCoachService.swift](FutureBody/Services/LocalCoachService.swift) |

[設計の背景](docs/PRODUCT_INSIGHTS.md) · [トレーニングの構成](docs/WORKOUT_DESIGN.md) · [配布前の確認](docs/RELEASE_CHECKLIST.md)

運動中に痛みや強い違和感がある場合は中止してください。

フォントは[LINE Seed JP](https://seed.line.me/index_jp.html)（© LY Corporation、SIL Open Font License 1.1）です。アプリ本体のライセンスは未設定です。
