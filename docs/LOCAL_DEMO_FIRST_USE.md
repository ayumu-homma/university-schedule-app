# 初回起動・TXTからの課題登録・空きコマ再計画

Flutter 3.44.4、Dart 3.12.2、JDK 21、Android SDKを使います。[以前のAndroid実測とクリーン取得手順](LOCAL_ACCEPTANCE_WALKTHROUGH.md)

この手順のソースは `9b7a5e04c7f4b4d195770422ee9a3b5348bded3d` です。取得したリポジトリでそのコミットに切り替え、`git status --short` の出力が空であることを確認します。`apps/mobile` で依存を固定し、Driftを生成してからビルドします。

外部配布用のビルドでは、ソース、Flutter SDK、Pubキャッシュを個人名の入らないパスに置きます。`.dart_tool/package_config.json` の参照先を確認し、分離したシンボルはAPKと別に保管します。署名を確認し、APKを展開して開発用データや作業PCのパスが残っていないことを照合します。

作成したProfile候補のSHA-256は `42ee2d57b964a93f28684da8668a7e6abc215b3012c306dfafba2eb9330ed2b7` です。ARM64とx86_64のアプリライブラリ、Flutter資産、Android資産を含む598項目を展開して検査し、APK署名v2を確認しました。以下の実物Pixel 7aの起動試験に、この候補を使いました。

```powershell
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter build apk --no-pub --flavor staging --profile --target-platform android-arm64,android-x64 `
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

## 実物Pixel 7aでの確認

Android 16（API 36）、2026年11月28日、日本時間。通常のAndroidランチャーから、アカウントなしで2つの初回経路を確認しました。

| 操作 | 実物Pixel 7aでの実測 |
| --- | --- |
| 見本を試す → 終了 → ランチャーから起動 | 月曜2限10:40〜12:10の架空授業と教室A101が再表示された。 |
| 自分の時間割を作る → 架空授業を1件コピー | 開始時の空の時間割からコピーでき、月曜2限と教室A101を照合できた。 |
| 架空TXTを選択 → 確認 → 修正版で期限を更新 → ランチャーから起動 | 日付が決まった課題だけを登録。再起動後は1件で、変更後の12月15日17:00と教室A101が残った。 |
| 土曜5限に移した架空授業をTodayで確認 → ランチャーから起動 | 16:20〜17:50・A101の現在の授業と、当日18:30締切の架空課題1件が再表示された。 |

実物Pixel 7a（Android 16）。通常ランチャーから開くと「見本を試す」と「自分の時間割を作る」を選べます。

<img src="assets/local-acceptance/r2-pixel-first-use-options.png" width="380" alt="実物Pixel 7aの初回画面。アカウント登録なしで見本を試すか自分の時間割を作れる">

実物Pixel 7a（Android 16）。架空TXTの候補から日付が確定した1件を選びます。期限未確定のメモは未選択のままです。

<img src="assets/local-acceptance/r2-pixel-txt-selection.png" width="380" alt="実物Pixel 7aのTXT候補画面。期限未確定の架空メモは未選択で、選択した1件を登録と表示">

実物Pixel 7a（Android 16）。修正版TXTから既存課題の編集を開き、12月15日17:00を確認して保存します。

<img src="assets/local-acceptance/r2-pixel-revised-deadline.png" width="380" alt="実物Pixel 7aの既存課題の編集。架空ゼミのレポートの締切は12月15日17時">

実物Pixel 7a（Android 16）。土曜のTodayを開くと、現在の架空授業の時刻・教室と締切1件が表示されます。

<img src="assets/local-acceptance/r2-pixel-today-before-restart.png" width="380" alt="実物Pixel 7aのToday。土曜日の現在の授業は16時20分から17時50分、教室A101。締切1件">

上の表と画像はSHA-256 42ee2d57b964…の測定です。この版では「今日」の下部にある現在の授業名が背景 #F8F9FB に対して #D7E0FF で描かれ、Pixelの実画像で1.25:1でした。修正と再測定の対象です。この版の実時計での朝通知と6問の操作数は未測定です。

## Today下部の授業名を読みやすくする修正

修正ソースは `feafe8ab94496bb8eb8abc418b7afbdf994eb5ac` です。上のビルド手順で固定した修正版APKのSHA-256は `26af7ff240c308727409f12448eb800d1db9bdfc4dc7cb9d06c01d6a70ba264d` です。ARM64とx86_64のアプリライブラリの更新、展開した598項目、署名v2、通常ランチャーのマニフェストを確認しました。カードの実際の背景に合うテーマ標準の文字色を使います。WindowsのFlutterテストで架空授業を用いてToday下部のカードを描画し、授業名の領域から前景と背景の実画素を照合しました。

| テーマ | 授業名 | カード背景 | Windowsの描画測定 |
| --- | --- | --- | --- |
| 明 | `#191B23` | `#F8F9FB` | 16.31:1 |
| 暗 | `#E3E2E6` | `#191F27` | 12.86:1 |

同じソースで `flutter analyze --no-pub` は指摘0件。Today・ホーム遷移・オフラインからの再起動の関連テストは14件合格でした。

```powershell
flutter test --no-pub --concurrency=1 test/today_v11_accessibility_test.dart `
  test/today_screen_test.dart test/today_home_navigation_test.dart `
  test/today_offline_restart_test.dart
```

修正前の実物Pixelの画像と、修正後のWindows描画はそれぞれ上の版・環境で確認した結果です。Androidの修正版は、通常ランチャーから入り、授業が現在となる時刻に「今日」の下部にある同じ授業名を明暗の両テーマで取り直します。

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

Windowsでは `flutter analyze --no-pub` が指摘0件、共通Dartテストが98件合格でした。Flutterの対象試験では、予定編集による50/40・0/90・70/20の再計算、ファイル版SQLiteの再オープン、アカウント別の下書き、v18・v19の移行、TXTの編集直後の確定を確認しました。

TXT解析は「課題名」と直後の「提出期限」の2行を読み取ります。大学LMSとの連携や画像・PDF読み取りはこのローカル入口の対象外です。接続用ビルドは [検証記録](TESTING.md) を参照してください。
