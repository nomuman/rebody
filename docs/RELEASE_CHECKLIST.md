# Re:Body の配布前チェック

## ビルドごとの対象

| ビルド | 確認する機能 |
| --- | --- |
| 12 | 端末内保存、匿名同期、時間の選択、コーチ、リマインダー |
| 13 | 上記に加えて招待、活動共有、友達からの通知 |

## 署名と書き出し

Xcodeで実機用のチームとBundle IDを選びます。配布スクリプトはローカルの環境変数 `DEVELOPMENT_TEAM` から署名先を読みます。チームの識別子と秘密鍵はリポジトリに入れません。

```sh
Scripts/release_app_store.sh
```

既定では新しい作業ディレクトリにIPAを出力します。`ARCHIVE_PATH` と `EXPORT_PATH` で出力先を指定できます。既存のパスを指定すると処理を中止します。

ストアに送信する場合に限り、次のいずれかを選びます。

| `EXPORT_DESTINATION` | 動作 |
| --- | --- |
| `export` | IPAの作成のみ。既定値 |
| `upload` | Xcodeのアカウントを使ってApp Store Connectへアップロード |
| `api-upload` | IPAを作り、設定済みのAPIキーで送信。`ASC_API_KEY_ID` と `ASC_ISSUER_ID` が必要 |

## 動作と表示

- [ ] 対象のバージョンとビルド番号、署名、通知用の設定を確認する。
- [ ] Firebase設定なしの起動、運動の中断・完了、再起動後の記録を確認する。
- [ ] 痛みがある場合の休止表示と、通知を拒否した場合の再設定を実機で確認する。
- [ ] 同期を有効にして、再接続による重複とアカウント削除後の残存データを確認する。
- [ ] 仲間機能を含む場合は[共有と通知の確認手順](SOCIAL_FEATURE_DESIGN.md)を2台で試す。
- [ ] 対象ビルドのデータ利用とPrivacy Manifest、[公開用の原稿](../public/privacy.html)、掲載中の説明を照合する。

## App Store Connect

- [ ] [掲載文案](APP_STORE_METADATA.md)、スクリーンショット、[審査メモ](APP_STORE_SUBMISSION.md)を対象ビルドに合わせる。
- [ ] 年齢区分、App Privacy、輸出コンプライアンス、配信地域で必要な情報を確認する。
- [ ] TestFlightで対象ビルドのインストールと起動を確認し、審査に提出するビルドを選ぶ。

[紹介ページ](https://future-body-app-20260816.web.app/) · [プライバシーポリシー](https://future-body-app-20260816.web.app/privacy) · [サポート](https://future-body-app-20260816.web.app/support)
