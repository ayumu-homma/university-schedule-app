# 予定の場所とメモが見える条件を確認する

「詳細まで」共有すると、相手の時間割にはその予定の場所とメモが表示されます。課題の提出状況は共有されません。予定作成ではメモ欄のすぐ下に、友だちの公開範囲では「詳細まで」の選択肢に説明を置きました。

## 準備

確認した実装は `c2990d8d41c0832e108cd04a7ec35722e9399be2` です。ローカル接続用APKは `8796e694f05e74487efa41d44dfaeebb3faa70a8333675d689525a20fa69b3e2`（Debug、x86_64）です。専用ローカルSupabase、架空の承認済み友だち1人を用意しました。接続値の設定は[開発環境の手順](SETUP.md#実バックエンドとの接続)と[モバイルのAndroid接続例](../apps/mobile/README.md)を参照します。

```powershell
git clone --branch codex/uni-schedule-sync-contrast https://github.com/ayumu-homma/university-schedule-app.git
Set-Location university-schedule-app
git switch --detach c2990d8d41c0832e108cd04a7ec35722e9399be2
Set-Location apps/mobile
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test --no-pub test/event_form_screen_test.dart test/friend_visibility_settings_screen_test.dart test/calendar_visibility_screen_test.dart
flutter build apk --debug --flavor staging --target-platform android-x64 --dart-define-from-file="$env:TEMP/uni-local-connect.json"
```

`uni-local-connect.json` はリポジトリ外に置く開発者自身の接続設定ファイルです。APKが使うキーはローカルの公開クライアントキーです。再ビルドでは署名と環境設定によりAPKのSHA-256が変わる場合があります。

## エミュレーターでの操作と実測

Android 16／API 36のエミュレーターを通常ランチャーから起動しました。画面は1080×2400 px／420 dpi。システムの文字設定1.0と2.0で、両画面とも説明の全文が表示され、「詳細まで」を選んだ状態を確認しました。画面幅350 dp・文字200%はWindows上のFlutterウィジェット試験で確認し、上記3ファイルの10件すべてが成功しました。

1. **予定作成**。「カレンダー」から「予定を追加」を押します。「メモ」の下に共有の説明があり、「この予定の公開範囲」から「詳細まで」を選べます。
2. **友だちの公開範囲**。「共有」から架空の友だちの時間割を開き、上部の「共有設定」を押します。「詳細まで」の説明を読み、同じ項目を選べます。

撮影のために選択した値は保存していません。試験後、文字設定を1.0に戻しました。画像は実行中のAndroidエミュレーター画面の切り抜きです。

### 予定作成

標準文字。

<img src="assets/local-acceptance/share-owner-form-standard.png" width="380" alt="Androidエミュレーターの予定作成。標準文字でメモ欄直下の共有説明と詳細までの選択値が見える">

文字設定2.0。

<img src="assets/local-acceptance/share-owner-form-large.png" width="380" alt="Androidエミュレーターの予定作成。文字設定2.0でメモ欄の説明全文と詳細までの選択値が見える">

### 友だちの公開範囲

標準文字。

<img src="assets/local-acceptance/share-owner-settings-standard.png" width="380" alt="Androidエミュレーターの公開範囲。標準文字の4つの選択肢と詳細までの説明、保存ボタンが見える">

文字設定2.0。

<img src="assets/local-acceptance/share-owner-settings-large.png" width="380" alt="Androidエミュレーターの公開範囲。文字設定2.0で4つの選択肢と詳細までの説明全文、保存ボタンが見える">

閲覧者側の共有4段階は、別の固定接続版で観測しました。[閲覧者側の手順・画像](https://github.com/ayumu-homma/university-schedule-app/blob/45cd0e869749c5ab41ca7a51b112bfdb5fae7366/docs/LOCAL_ANDROID_FIXED_SHARING.md)
