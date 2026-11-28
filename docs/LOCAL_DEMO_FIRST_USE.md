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

### 公開提出日程を使ってTXTを追試する

WindowsのFlutterテストで、固定候補 `76beff1b…` の実装 `59042868…` にある資料取込画面、ローカルTXT解析、Drift保存を通します。ファイル選択だけをテストデータで置き換えます。以下は公開資料から転記した締切の事実で、課題本文や氏名は取り込んでいません。

| 公開資料の事実 | テスト入力と確認する結果 |
| --- | --- |
| 15-281 HW9の標準期限は2025年4月11日23:59 EDT（4月12日12:59 JST）。 [出典1ページ目](https://www.cs.cmu.edu/~15281-s25/assignments/written/hw9_blank.pdf#page=1) | 延長後の日付4月14日12:59 JSTを意図的に入力。根拠欄で取り込んだ日付を読み、候補を4月12日12:59へ修正します。根拠欄は元の入力を保持します。 |
| 15-281 HW10の標準期限は2025年4月18日23:59 EDT（4月19日12:59 JST）。 [出典1ページ目](https://www.cs.cmu.edu/~15281-s25/assignments/written/hw10_blank.pdf#page=1) | そのまま確認し、HW9と併せて登録します。 |
| 15-410 Project 3の掲載日は2026年11月16日。表に時刻はありません。 [Important Dates](https://www.cs.cmu.edu/~410/schedule.html) | 日付だけの行は候補と根拠を表示します。期限時刻は未確定で、全選択しても登録対象になりません。 |

[ラベル付きTXT](../apps/mobile/test/fixtures/document_import_cmu/structured.txt)では候補3件・保存前0件です。修正して「すべて選択」→「選択した2件を登録」を押すと、課題2件・試験0件になります。SQLiteでHW9とHW10の正しい期限を確認します。

[ラベルなしTXT](../apps/mobile/test/fixtures/document_import_cmu/table-style.txt)では、同じ公開期限を2行入れても候補は0件、登録ボタンは無効、保存0件でした。現行のTXT解析で日程を拾うには、`課題名：` と `提出期限：` を隣り合う行にしてください。対象はこの2入力です。

```powershell
Set-Location apps/mobile
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter test --no-pub --concurrency=1 test/document_import_public_deadlines_test.dart
```

模擬PDFの既存試験では、架空のp.12の根拠、候補の編集・除外・選択登録を確認しています。上記の公開PDFは締切の出典です。公開版ではそのPDF自体や画像の実抽出精度は測定していません。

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

同じ修正版APKを実物Pixel 7a（Android 16、API 36）に入れ、通常ランチャーからアカウントなしの初回2経路を確認しました。架空TXTの2候補のうち期限付きの1件を登録し、同じTXTの再取込は新規0件でした。修正版の12月15日17:00を既存課題に反映し、ランチャーからの冷起動後に授業・課題各1件と教室A101を読み戻しました。

実物Pixel 7a（Android 16）で、架空授業の授業中に「今日」の下部へ移動します。Androidのディスプレイ設定でダークテーマを切り替え、同じ授業名を読み戻します。2026年11月28日17:19と17:21 JSTに撮影した画素では、明テーマ16.31:1、暗テーマ12.86:1でした。

<img src="assets/local-acceptance/r2-pixel-course-light.png" width="380" alt="実物Pixel 7aの明テーマ。現在の架空授業の名前と16時20分から17時50分、教室A101">
<img src="assets/local-acceptance/r2-pixel-course-dark.png" width="380" alt="実物Pixel 7aの暗テーマ。現在の架空授業の名前と16時20分から17時50分、教室A101">

この修正版の自然なOS通知から次の授業詳細までの実物試験は0/3です。日曜はローカルデモの対応時限がなく、通常UIでも時刻付きの次の授業を用意できません。上の写真は土曜の授業中にTodayを開いた画面です。

## 空きコマ再計画

計画の開始を10:35、課題の締切を13:50とし、11:00〜13:00に個人予定を登録します。終了時刻の初期表示は22:00ですが、割付は課題の締切までです。「空きコマ計画」で残作業90分、最低枠30分とし、25分と50分の空きを確認します。割付は50分、不足は40分です。

「別の予定を追加」で13:00〜13:50の個人予定を保存すると、割付0分・不足90分になります。追加した予定を削除し、11:00開始の予定を「この日の個人予定を編集」から開き、終了時刻を12:40に変えます。割付70分・不足20分になります。アプリを終了して開き直し、同じ課題と日付の条件・結果を照合します。作業候補を予定に反映するには「予定に追加」から登録を確認します。

### Androidエミュレーターでの固定6問

Android API 36のエミュレーターに、明暗を測定した実物Pixelと同じSHA-256 `26af7ff240c308727409f12448eb800d1db9bdfc4dc7cb9d06c01d6a70ba264d` をインストールしました。エミュレーターの試験時計と架空授業・課題・予定を使って、通常ランチャーから6問を実測しました。スクロール、タイトル入力、時刻ピッカーの入力モード切替は画面・確定・保存の操作数に含めず別に数えました。

| 問 | 実測した結果 | 操作 | スクロール | タイトル入力 | 時刻ピッカー切替 |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 次の授業 | 10:40・教室A101 | 0 | 0 | 0 | 0 |
| 2 授業前の未提出課題 | Due Before Class・10:00 | 1 | 0 | 0 | 0 |
| 3 14:00の期限超過 | Morning Exercise・13:50 | 1 | 2 | 0 | 0 |
| 4 残90分、最低30分 | 13:00〜13:50の50分を割り付け、不足40分 | 8 | 3 | 0 | 1 |
| 5 13:00〜13:50を予定でふさぐ | 割付0分・不足90分、条件再入力0回 | 2 | 0 | 1 | 0 |
| 6 追加予定を削除し、元の予定を12:40に短縮 | 12:40〜13:50の70分を割り付け、不足20分、条件再入力0回 | 9 | 0 | 0 | 1 |

問6の初回では自動操作が日付選択の枠を押し、誤って11日が選ばれました。無効な日付では保存後も編集画面に留まったため、29日に直して13操作で同じ結果を確認しました。表は正しい日付へ直接アクセスするよう自動操作を直した再測定です。別途、アプリを終了して通常ランチャーから冷起動し、計画日、開始10:35、残90分、最低30分、割付70分と不足20分が再入力なしで戻ることを確認しました。人の所要時間は未計測です。

Android API 36エミュレーター。締切13:50までに使える50分を確認し、残り40分を読み取ります。

<img src="assets/local-acceptance/r2-emulator-planner-50-40.png" width="380" alt="Androidエミュレーターの計画。残作業90分、最低30分、13時から50分の割付、不足40分">

Android API 36エミュレーター。予定の保存後に同じ計画が再表示され、割付0分・不足90分になります。

<img src="assets/local-acceptance/r2-emulator-planner-0-90.png" width="380" alt="Androidエミュレーターで固定予定を追加した後の計画。残90分、最低30分、割付0分、不足90分">

Android API 36エミュレーター。元の予定を短縮した後、アプリを終了して通常ランチャーから開き、条件と割付70分・不足20分を読み戻します。

<img src="assets/local-acceptance/r2-emulator-planner-70-20-reopened.png" width="380" alt="Androidエミュレーターの冷起動後。残90分、最低30分で12時40分から70分の割付、不足20分を表示">

## 下部の課題・テストを語単位で読む

上の実物Pixel画像では「課題・テスト」の末尾だけが次の行に回っています。ソース `a399f1c74a2cc7d3723d34905509775961abcf2a` は、狭幅または文字拡大時に「課題」と「テスト」をそれぞれ1行で表示します。通常のタブ操作で元の課題・テスト画面へ移動できます。Today上部では授業時刻・教室を先に読み、当日の締切件数と必要な操作へ進む配置を用いました。[Flightyの設計記録](https://developer.apple.com/news/?id=970ncww4)

Flutterで360・412 dp幅の縦画面を含む文字2倍にし、2つの語が各1行に収まり、タブのタップ領域が48 dp以上で画面が切り替わることを確認しました。Profile APK SHA-256は `a601c79ec5fad35f015e85f777ca3101a3bc721fef270d4040bdf74496369305` です。同じビルド手順で作り、両ABI、展開598項目、署名v2を確認しました。このAPKをAndroid API 36エミュレーターに入れ、通常ランチャー→ホーム→Today→下部の「課題」「テスト」を実測しました。

| エミュレーターの幅 | 文字倍率 | タップ領域 | 実測結果 |
| --- | ---: | ---: | --- |
| 411.4 dp | 2.0 | 82.3 × 88 dp | 課題とテストが各1行。タップで課題・テスト画面が開く。 |
| 360 dp | 2.0 | 72 × 88 dp | 課題とテストが各1行。タップで課題・テスト画面が開く。 |

試験時計の月曜08:10にTodayを開き、次の授業10:40〜12:10・A101、締切件数、課題・テストへの操作を順に確認します。360 dpの写真では「カレンダー」の末尾の長音記号にも折返しが見られます。

<img src="assets/local-acceptance/r2-workload-nav-412-today.png" width="380" alt="Androidエミュレーター、幅411.4 dp、文字2倍。Today上部に授業時刻と教室、下部で課題とテストが各1行">
<img src="assets/local-acceptance/r2-workload-nav-360-today.png" width="380" alt="Androidエミュレーター、幅360 dp、文字2倍。教室A101、締切件数、2行で読み取れる課題とテストのタブ">

このAPKでも固定6問を再測定し、6/6正答でした。主操作は0／1／1／8／2／9、別計スクロールは0／0／2／3／0／0。問5と問6は条件再入力0回で、結果は上の表と一致しました。通常ランチャーから冷起動し、11月29日、開始10:35、残90分、最低30分、割付70分・不足20分を条件再入力なしで読み戻しました。

同じAPKの課題・テストで、提出済みの架空課題を未着手に戻しました。アプリを終了し通常ランチャーから冷起動すると、Todayで同じ10:00締切を再表示しました。上の明暗の配色測定は `26af7ff240c3…` の証拠です。

### 実物Pixel 7aの文字サイズ200％

11月28日18:39〜18:45 JST、同じ `a601c79ec5fa…` をAndroid 16の実物Pixel 7aで確認しました。「ユーザー補助」→「表示サイズとテキスト」でフォントサイズを上限に設定しました。[Android公式の設定手順](https://developer.android.com/about/versions/14/features#non-linear-font-scaling)

通常ランチャーから起動し、「見本を試す」→「今日の予定を見る」と進みます。下部の「課題」「テスト」が各1行で、アクセシビリティは5タブ中3番目を報告します。216×231ピクセルのタブを1回押すと「課題・テスト」が開きます。この実機幅では「カレンダー」は1行でした。遷移先では「テスト 1件」の「件」が単独で改行され、概要でも期限切れと今日の件数で数と単位が別行になりました。

<img src="assets/local-acceptance/r2-pixel-200-today.png" width="380" alt="実物Pixel 7a、文字サイズ200％の今日。下部の課題とテストが各1行">
<img src="assets/local-acceptance/r2-pixel-200-workload.png" width="380" alt="実物Pixel 7a、下部の課題・テストを1回押した後。課題・テスト画面が開き、上部のテスト1件の単位は2行目">

フォントサイズを試験前に戻し、設定のスライダーが試験前と画素単位で一致することを確認しました。通常の朝通知は、このAPKでは0/3です。

### 文字200％で件数を読む

件数表示のソースは `5904286876092183654898f02e2c69335c8e9b53` です。上と同じProfileのコマンドで作成したAPKのSHA-256は `76beff1be7072866672f9cd8751e7744543fc890c928d83e800ce02458a854b4`。ARM64とx86_64、署名v2、展開598項目を確認しました。以下の比較はAndroid API 36のエミュレーターで、幅360 dp、文字200％、同じ架空データを使用しました。

1. 下のコマンドで11件の架空課題を含むTXTを作り、Androidのダウンロード領域に置きます。2026年11月28日の試験では、前日の18:00を締切にしました。
2. 通常ランチャーから「見本を試す」で開始します。追加→「資料から予定を見つける」→「TXTファイルを選ぶ」から候補11件を確認し、全選択で登録します。
3. 一覧で課題12件、テスト1件、未提出・期限切れ12件、今日0件を確認します。「期限切れの課題」は、見出しが改行しても「12件」は1行に収まります。
4. 課題とテストを各1タップで切り替えます。読み上げ用の各ボタンは名前・件数・選択状態を1回のフォーカスで報告します。360 dpでは、標準文字で各160×48 dp、文字200％では各160×94 dpでした。200％時の領域は比較した旧版と同じです。

```powershell
1..11 | ForEach-Object {
  '課題名：架空の件数確認 {0:D2}' -f $_
  '提出期限：2026-11-27 18:00 JST'
} | Set-Content -LiteralPath 'UniSchedule-Synthetic-Count-11.txt' -Encoding utf8NoBOM
```

変更前 `a601c79ec5fa…` では期限概要の「今日 0件」が分かれました。変更後は拡大時に操作を下に配置し、本文の件数と見出しの「12件」をまとめています。

<img src="assets/local-acceptance/r2-counts-360-200-before.png" width="380" alt="エミュレーター、旧版の幅360 dp・文字200％。期限概要で今日0の次の行に件が表示される">
<img src="assets/local-acceptance/r2-counts-360-200-after.png" width="380" alt="エミュレーター、修正版の幅360 dp・文字200％。課題12件とテスト1件、期限概要の12件と0件がそれぞれ同じ行">
<img src="assets/local-acceptance/r2-counts-360-200-heading.png" width="380" alt="修正版で下にスクロールした期限切れの課題見出し。括弧内の12件が同じ行">

### 実物Pixel 6で件数を確認する

Android 16の実物Pixel 6に固定 `76beff1be707…` を入れ、通常ランチャーから上記の11候補を1回で登録しました。標準文字とOSの最大文字で、課題12件・テスト1件、未提出12件・期限切れ12件・今日0件を確認しました。見出しの「（12件）」も一続きに読めます。課題→テスト→課題を各1タップで切り替え、選択表示と一覧が一致しました。

最大文字は「表示サイズとテキスト」でフォントを元の位置から5段階上げ、拡大ボタンが無効になるところまで設定しました。倍率の数値は端末APIから取得していません。課題ボタンは488×126 pxから488×247 px、テストは487×126 pxから487×247 pxになりました。試験後に5段階戻し、設定スライダーが元の画像と全画素一致することを確認しました。11月28日19:47 JSTに端末を返却しました。

<img src="assets/local-acceptance/r2-counts-pixel6-standard.png" width="380" alt="実物Pixel 6の標準文字。課題12件、テスト1件、今日0件、期限切れ見出しの12件が読める">
<img src="assets/local-acceptance/r2-counts-pixel6-maximum-assignments.png" width="380" alt="実物Pixel 6の最大文字。課題を選択し、12件と0件を数字と単位に分けず表示">
<img src="assets/local-acceptance/r2-counts-pixel6-maximum-exams.png" width="380" alt="実物Pixel 6の最大文字。テストを1回押した後に、選択状態と架空の中間テスト1件を表示">

この固定版の実物端末での自然な朝通知は0/3です。

### 件数修正版で固定6問を再測定する

同じ `76beff1be707…` をAndroid API 36の専用エミュレーターで通常起動し、上記の固定6問を合成時計で再測定しました。開始前に架空課題を未着手に戻し、計画を塞いでいた別の試験予定を外して、最初の計画は保存済み下書きのない架空課題から始めました。この準備と測定中の操作は別に記録しました。

| 問 | 画面で確認した答え | 主操作 | スクロール |
| --- | --- | ---: | ---: |
| 1 | 次の授業は10:40、教室A101 | 0 | 0 |
| 2 | 授業前に締め切る課題は Due Before Class、10:00 | 1 | 0 |
| 3 | 14:00時点で Morning Exercise の13:50が期限超過。Evening Report の17:00は期限前 | 1 | 2 |
| 4 | 13:00〜13:50を50分割付、不足40分 | 8 | 3 |
| 5 | 13:00〜13:50に予定を追加すると割付0分、不足90分 | 2 | 0 |
| 6 | 予定終了を12:40に短縮すると70分割付、不足20分 | 9 | 0 |

問5のタイトル入力1回、問4と問6の時刻入力モード切替各1回は別計です。問5・6で日付・開始時刻・作業条件を再入力した回数は0回でした。終了後に通常ランチャーから冷起動して、11月29日・開始10:35・残90分・最低30分・割付70分・不足20分も再入力なしで表示しました。実物端末の自然な通知試験には、この合成時計を使いません。

<img src="assets/local-acceptance/r2-76be-study-50-40.png" width="380" alt="同じ固定APKのAndroidエミュレーター。残90分、最低30分。13時から50分を割付、不足40分">
<img src="assets/local-acceptance/r2-76be-study-70-20-cold.png" width="380" alt="同じAPKを冷起動した空きコマ計画。保存した条件で12時40分から70分を割付、不足20分">

### 件数修正版で提出・取消と時間割を追試する

Android 16（API 36）エミュレーターで、先行デモの架空データを保持して固定Profile APK `76beff1be707…` を上書きインストールし、端末上でAPKのSHA-256を確認しました。

1. 「課題・テスト」→「未提出」で、架空の「計算量レポート」の「提出済みを記録」を押します。アプリのプロセスを終了し、Androidランチャーから起動して「提出済み」を開くと、同じ課題が提出後の履歴に残っています。
2. その課題の状態を押して「未着手に戻す」を選びます。取消のメッセージを確認し、もう一度冷起動して「未提出」を開きます。元の締切を過ぎた同じ課題が「期限切れの課題」に戻り、提出を再度記録できます。

<img src="assets/local-acceptance/r2-76be-assignment-submitted-cold.png" width="380" alt="Androidエミュレーター。冷起動後の提出後の履歴に、提出済みの計算量レポートが表示される">
<img src="assets/local-acceptance/r2-76be-assignment-open-cold.png" width="380" alt="Androidエミュレーター。取消して冷起動した後、計算量レポートは未提出の期限切れ一覧に戻る">

3. 「時間割」→「日ごと」→「月」で2限を確認します。「週全体」でも同じ科目とA101を確認します。週表示の月曜2限を押すと、確認画面に10:40〜12:10とA101が表示されます。「授業の詳細を開く」で科目名、月曜2限、A101が一致します。

<img src="assets/local-acceptance/r2-76be-timetable-day.png" width="380" alt="Androidエミュレーターの日表示。月曜2限10時40分から12時10分にアルゴリズムとデータ構造Ⅰ、A101">
<img src="assets/local-acceptance/r2-76be-timetable-week.png" width="380" alt="Androidエミュレーターの週表示。月曜2限の同じ科目タイルにA101">
<img src="assets/local-acceptance/r2-76be-timetable-course.png" width="380" alt="Androidエミュレーターの授業詳細。週表示から開いた同じ科目の月曜2限とA101">

### 件数修正版のウィジェットから授業詳細を開く

Android 16（API 36）エミュレーターのホームで空白を長押しし、「Widgets」で「Uni Schedule (Staging)」を検索します。「月曜から金曜までの時間割」の4×4を選んで「Add」を押します。「今週の時間割」で月曜2限のセルを1回押します。固定Profile APK `76beff1be707…` では、同じ「アルゴリズムとデータ構造Ⅰ」の授業詳細に月曜2限とA101が表示されました。ウィジェット上では長い科目名が省略されます。

<img src="assets/local-acceptance/r2-76be-week-widget.png" width="380" alt="Androidエミュレーターのホームに追加した今週の時間割。月曜2限10時40分から12時10分に架空の科目セル">
<img src="assets/local-acceptance/r2-76be-week-widget-course.png" width="380" alt="Androidエミュレーター。ウィジェットの月曜2限を押した先に同じ科目の授業詳細とA101">

## ローカルテスト

```powershell
flutter analyze
flutter test test/demo_first_use_test.dart test/document_import_composition_test.dart `
  test/document_import_chat_screen_test.dart test/personal_study_plan_sheet_test.dart `
  test/app_database_migration_test.dart test/storage_preparation_test.dart
```

Windowsでは `flutter analyze --no-pub` が指摘0件、共通Dartテストが98件合格でした。Flutterの対象試験では、予定編集による50/40・0/90・70/20の再計算、ファイル版SQLiteの再オープン、アカウント別の下書き、v18・v19の移行、TXTの編集直後の確定を確認しました。

単体・ウィジェットのローカル全件を追試するには、同じ `apps/mobile` ディレクトリから `python ../../scripts/run_flutter_local_tests.py` を実行します。クリーン取得したWindows環境で、同ランナーの `--list` で選んだ143ファイルを `flutter test --no-pub --enable-vmservice --concurrency=1 --reporter expanded` に渡しました。`a399f1c7…` 対応の下部ナビ版は864件合格、`59042868…` の件数修正版は866件合格。両方とも既存条件により3件スキップ、失敗0件、静的解析の指摘0件でした。認証済みバックエンドを使う接続テストは [検証記録](TESTING.md) に手順があります。

TXT解析は「課題名」と直後の「提出期限」の2行を読み取ります。大学LMSとの連携や画像・PDF読み取りはこのローカル入口の対象外です。
