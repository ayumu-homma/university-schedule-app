# Androidで課題の競合を確認する端末内試験

Android 16／API 36の専用エミュレーターで、次版の設定画面を開きました。実装は `ead98d80025b74bfc45bc231a9a24bafec8867c6`、架空入力は `f081bcedc7cef08dc4e86a997c863bf0a3d45554` の[設定画面テスト](../apps/mobile/test/demo_app_controller_sync_test.dart)と同じです。端末内試験APKのSHA-256は `70c44e0e824c2365ec9316d296fa3fbb3043bb2e02f9a0d6c7031c408d8f9cdf` です。

端末内試験の起動入口は、SQLiteの起動時照合を通し、架空のアカウントと競合1件をインメモリのDriftに用意してから、実装本体の設定画面を表示します。画面上部の「端末内試験・架空データ」は、そのSQLiteの保存済み締切と未解決件数を読み戻す試験表示です。本物の認証と遠隔同期は試験入口で置き換えています。配布APKや接続用APKの通常入口による競合再現は別の受入項目です。

## 同じ操作を追試する

1. [README](../README.md#最短のローカルデモ)の依存とDrift生成を、試験専用のクリーンな取得先で済ませます。
2. `apps/mobile` で [端末内試験のDart入口](../apps/mobile/integration_test/conflict_review_fixture.dart)を `lib/conflict_review_fixture.dart` にコピーします。試験専用の `android/app/build.gradle.kts` のstaging設定で `applicationIdSuffix` を `.conflictfixture`、`appLabel` を `Uni Schedule 検収用`、`authScheme` を `unischedule-conflict-fixture` に変更します。既存アプリとは別のパッケージで起動します。
3. 端末内試験APKをビルドし、専用のAndroid x86_64エミュレーターへ導入します。ランチャーの「Uni Schedule 検収用」から設定を開きます。

```powershell
flutter build apk --flavor staging --debug --no-pub --target-platform android-x64 `
  --target lib/conflict_review_fixture.dart `
  --dart-define=APP_ENV=local --dart-define=APP_DEMO_MODE=true `
  --dart-define=APP_DEEP_LINK_SCHEME=unischedule-staging
```

## 実測した操作と結果

「Schedule sync」を開き、架空課題の「サーバー版」を押します。同じ画面に「この端末の締切」19:00と「サーバーの締切」18:00が表示されました。

<img src="assets/local-acceptance/r2-android-conflict-fixture-open.png" width="380" alt="Android 16エミュレーターの端末内試験。架空課題のこの端末の締切は19時、サーバーの締切は18時">

「キャンセル」を押すと、SQLiteの読み戻しは保存済み19:00、競合1件のままでした。

<img src="assets/local-acceptance/r2-android-conflict-fixture-cancel.png" width="380" alt="Android 16でキャンセル後。保存済み19時、競合1件">

同じ競合を開き直して「サーバー版を使用」を押すと、SQLiteの読み戻しは保存済み18:00、競合0件になりました。

<img src="assets/local-acceptance/r2-android-conflict-fixture-confirm.png" width="380" alt="Android 16でサーバー版を採用した後。保存済み18時、競合0件">
