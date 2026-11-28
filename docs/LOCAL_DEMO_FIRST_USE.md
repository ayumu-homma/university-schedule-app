# 初回起動・TXTからの課題登録・空きコマ再計画

Flutter 3.44.4、Dart 3.12.2、JDK 21、Android SDKを使います。[以前のAndroid実測とクリーン取得手順](LOCAL_ACCEPTANCE_WALKTHROUGH.md)

クリーンなチェックアウトの `apps/mobile` で依存を固定し、Driftを生成してからビルドします。

```powershell
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter build apk --flavor staging --profile --target-platform android-arm64,android-x64 `
  --split-debug-info "$env:TEMP/uni-schedule-profile-symbols" `
  --dart-define=APP_ENV=local `
  --dart-define=APP_DEMO_MODE=true `
  --dart-define=APP_DEMO_FIRST_USE=true `
  --dart-define=APP_DEEP_LINK_SCHEME=unischedule-staging
```

## 操作と合格条件

1. 新規インストールしたアプリをランチャーから開きます。「見本を試す」ではサンプルの時間割と課題が表示されます。「自分の時間割を作る」では空の時間割から始まり、同じ架空大学の授業テンプレートを検索できます。別々の新規インストールで2つの入口を確認します。
2. 「自分の時間割を作る」で授業テンプレートを1件コピーします。日・週時間割とTodayから時間と教室を照合します。Todayで次の授業を確認するには、対象曜日の授業開始前に開きます。
3. 以下のUTF-8のTXTを端末に保存し、資料取り込みで「TXTファイルを選ぶ」を使います。「架空ゼミのレポート」には日本時間17:00の期限、「架空ゼミの発表メモ」には「期限未確定」が表示されます。原文を確認し、日付が確定した1件だけを登録します。
4. アプリのプロセスを終了し、データを保持したままランチャーから開きます。初回選択が再表示されず、コピーした授業と確定した課題が各1件残ります。元のTXTを選び直すと候補は登録済みと表示されます。期限を12月15日に変えたファイルでは、変更後の期限を確認し、「この期限で既存の課題を編集」から保存します。課題一覧に変更後の期限で1件残ることを確認します。

```text
課題名：架空ゼミのレポート
提出期限：2026/12/14 17:00

課題名：架空ゼミの発表メモ
提出期限：未定
```

## 空きコマ再計画

同日の10:35から13:50までを計画範囲とし、11:00〜13:00に個人予定を登録します。「空きコマ計画」で残作業90分、最低枠30分とし、25分と50分の空きを確認します。割付は50分、不足は40分です。

「別の予定を追加」で13:00〜13:50の個人予定を保存すると、割付0分・不足90分になります。追加した予定を削除し、11:00開始の予定を「この日の個人予定を編集」から開き、終了時刻を12:40に変えます。割付70分・不足20分になります。アプリを終了して開き直し、同じ課題と日付の条件・結果を照合します。作業候補を予定に反映するには「予定に追加」から登録を確認します。

## ローカルテスト

```powershell
flutter analyze
flutter test test/demo_first_use_test.dart test/document_import_composition_test.dart `
  test/document_import_chat_screen_test.dart test/personal_study_plan_sheet_test.dart `
  test/app_database_migration_test.dart test/storage_preparation_test.dart
```

TXT解析は「課題名」と直後の「提出期限」の2行を読み取ります。大学LMSとの連携や画像・PDF読み取りはこのローカル入口の対象外です。接続用ビルドは [検証記録](TESTING.md) を参照してください。
