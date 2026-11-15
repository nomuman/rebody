# Re:Body

自由時間の前に短い筋トレを始め、日々の運動を記録するiOSアプリです。SwiftUIで実装しており、Xcodeのプロジェクト名は `FutureBody` です。

## 実装している機能

- 今日の目的、使える時間、疲れ具合、身体の状態に応じたメニューの選択
- 2分・10分・15分以上の運動メニューと中断の確認画面
- 完了記録の端末内保存、記録画面、毎日20:50のリマインダー設定
- Firebase Authenticationの匿名アカウントとFirestoreによる記録の同期
- 招待コードでつながる仲間一覧、活動日数・連続日数の表示
- 仲間の運動完了を知らせる通知のクライアント・サーバー処理
- iPhone内で短い励ましの文を作るAIコーチと、生成できない場合の定型文

AIコーチは既存の運動メニューを変更せず、始めるための一言を生成します。Apple Foundation Modelsを利用できるiOS 26以降の端末では端末内モデルを使い、それ以外ではローカルの定型文を使います。

## 動かし方

アプリの対象はiOS 17以上です。`FutureBody.xcodeproj` をXcodeで開き、署名先と実行先を選んで起動してください。Foundation Modelsを含むコードのビルドには、対応するSDKを備えたXcodeが必要です。

Firebase設定ファイルはリポジトリに含めていません。自分のFirebaseプロジェクトを使う場合は、iOS用設定を `FutureBody/GoogleService-Info.plist` に配置します。設定がない場合は端末内保存で起動する構成です。

同期にはFirebase AuthenticationとFirestoreの設定が必要です。仲間機能と通知には、加えてCloud Functions、FCM、APNsの設定が必要です。コードの存在は、接続先へのデプロイや通知の到達を示すものではありません。

## 実装と確認範囲

運動記録、同期、仲間機能、AIコーチの実装をこのリポジトリで管理しています。本人写真から未来画像を作る機能、Family Controls / Device Activity、Sign in with Appleは今後の検討項目です。未来シナリオの画面は画像生成の実装を意味しません。

運動を中断すると画面を閉じ、途中の内容は記録しません。中断位置を保存して後から再開する機能は実装していません。

今回のREADME更新ではコードと設定を照合しました。実機での動作、通知の到達、Firebaseの稼働状態、App Storeの配信状態は確認していません。過去のビルド記録と残作業は [リリースチェックリスト](docs/RELEASE_CHECKLIST.md) にあります。

## コードと資料

| 場所 | 内容 |
|---|---|
| [FutureBody/Views](FutureBody/Views) | ホーム、運動、記録、設定、仲間の画面 |
| [WorkoutStore.swift](FutureBody/Store/WorkoutStore.swift) | 端末内保存、記録の統合、リマインダー |
| [FutureBody/Services](FutureBody/Services) | Firebase同期、仲間機能、AIコーチ |
| [functions/src/index.ts](functions/src/index.ts) | 招待・共有設定・運動完了通知のサーバー処理 |
| [FutureBodyTests](FutureBodyTests) | 記録の統合などのユニットテスト |
| [製品方針](docs/PRODUCT_INSIGHTS.md) | 利用者の課題と設計原則 |
| [AIの構成](docs/AI_ARCHITECTURE.md) | 端末内AIの役割と制約 |

テストはXcodeの `FutureBodyTests` スキームから実行できます。今回の文書更新ではアプリのビルド・テストは実行していません。

## 利用上の注意

医療行為や診断を行うアプリではありません。痛みや強い違和感がある場合は運動を中止してください。

LINE Seed JPフォントを使用しています。フォントの利用条件は [SIL Open Font License 1.1](https://seed.line.me/index_jp.html) に従います。アプリコードのライセンスは未設定です。
