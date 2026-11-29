# Androidの通常入口で授業・課題・空きコマ計画を追試する

実装は `d05e96f895d327429afe54377398bbc81a6c74db`。実測したstaging Profile APKのSHA-256は `2ddcd91f8df1e1fc3da27ebf2e0397263acb1f0db5f4bad35eab3245b28ad5f2`。依存と起動は[README](../README.md#最短のローカルデモ)を参照してください。APKの配布時は署名やビルド環境によりハッシュが変わり得ます。

画面はAndroid 16／API 36のオフラインエミュレーター（1080px幅、表示密度420dpi、文字サイズ標準）で撮影しました。日付付きの観測は専用端末の試験用時計です。実物Pixelの通知到着時刻は[実機の記録](LOCAL_ACCEPTANCE_WALKTHROUGH.md#google-pixel-7a実機android-16--api-36の実測)にあります。

## 今日と提出履歴

1. 通常起動し、月曜2限10:40〜12:10に「アルゴリズムとデータ構造Ⅰ」、教室A101を登録します。同日の課題は `Due Before Class` 10:00、`Morning Exercise` 13:50、`Evening Report` 17:00とします。
2. 月曜8:10にホームの「今日の予定を見る」を選びます。次の授業に時間とA101が表示され、`Due Before Class` に10:00が出ます。14:00の「今日」では `Morning Exercise` が期限超過、`Evening Report` が17:00締切です。
3. `Due Before Class` の「提出済みを記録」を選んでアプリを終了し、ランチャーから開き直します。「課題・テスト」→「提出済み」で提出後の履歴に出ます。状態ボタンから「未着手に戻す」を選び、再度終了・起動すると「今日」に10:00締切として戻ります。

<img src="assets/local-acceptance/r2-2dd-submitted.png" width="380" alt="Androidエミュレーターの提出後の履歴。Due Before Classに提出済みと今日10時の締切が表示されている">

提出の記録後に開き直した課題一覧です。

<img src="assets/local-acceptance/r2-2dd-reverted.png" width="380" alt="Androidエミュレーターの今日。次の授業10時40分から12時10分とA101、未着手に戻した課題の10時締切が表示されている">

「未着手に戻す」を選んだ後に開き直した「今日」です。

## 時間割とAndroidホームウィジェット

「時間割」の「日ごと」と「週全体」で月曜2限を確認します。Androidホーム画面を長押しし、Widgetsから `Uni Schedule (Staging)` の「月曜から金曜までの時間割」4×4を追加します。月曜2限のセルを1回押すと、同じ授業詳細に月曜2限とA101が表示されます。実測幅のウィジェットでは長い授業名は省略され、そのセル内で教室を目視できませんでした。読み上げ用のラベルと、タップ後の授業詳細にA101がありました。

<img src="assets/local-acceptance/r2-2dd-widget.png" width="380" alt="Androidエミュレーターの今週の時間割ウィジェット。月曜2限のセルがあり、授業名の後半が省略されている">

「今週の時間割」の月曜2限を押します。

<img src="assets/local-acceptance/r2-2dd-widget-detail.png" width="380" alt="Androidエミュレーターでウィジェットから開いた授業詳細。授業名、月曜2限、A101が表示されている">

遷移先の授業詳細で、授業名と教室を照合します。

## 空きコマ計画

日曜13:50締切の `Study Plan Sample` と同日11:00〜13:00の `Fixed Study Block` を登録します。開始10:35、終了22:00、残作業90分、最低作業枠30分を「今日」→課題の「空きコマ計画」に入力します。締切までの25分枠（10:35〜11:00）は最低枠を下回り、50分枠（13:00〜13:50）が割り付けられます。

| 操作 | 実測 |
| --- | --- |
| 元の固定予定だけで計算 | 割付50分・不足40分 |
| 「別の予定を追加」で13:00〜13:50を保存 | 割付0分・不足90分 |
| 追加した予定を削除し、元の予定の終了を12:40に変更 | 割付70分・不足20分 |
| アプリを終了し、通常起動して同じ計画を開く | 残90分・最低30分・開始10:35と割付70分・不足20分が再表示 |

<img src="assets/local-acceptance/r2-2dd-study-plan.png" width="380" alt="Androidエミュレーターの空きコマ計画。残90分、最低30分、割付50分、不足40分が表示されている">

元の固定予定だけを置いたときの結果です。

## Flutterの追試

READMEの依存取得とDrift生成のあと、`apps/mobile`で以下を実行します。

```powershell
flutter test --no-pub --concurrency=1 test/today_home_navigation_test.dart test/today_offline_restart_test.dart test/assignment_list_screen_test.dart test/timetable_screen_test.dart test/personal_study_plan_sheet_test.dart
```

## 朝アラームの設定・予約・Today遷移のホスト試験

署名候補 `a8c5b02c…` と同じソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b` で、Flutter 28件とAndroid JVM 20件を確認しました。固定配布版 `5c6c25b0…` と比較し、検査対象の通知設定、朝アラーム、受信処理、AndroidManifestとTodayへのディープリンクのソースは一致しました。

Flutterでは初期のオフ、保存、権限を求める前の説明、曜日・Asia/Tokyoの次回計算、起動時の通知リンクからTodayへの遷移を検証しました。JVMでは朝アラームの次回計算・所有者別設定・再起動時の再予約に加え、一般のローカル通知の発行と重複防止を検証しました。

`apps/mobile` と、その下の `android` で順に実行します。

```powershell
flutter test --no-pub --concurrency=1 test/morning_alarm_schedule_test.dart test/morning_alarm_platform_test.dart test/morning_alarm_controller_test.dart test/deep_link_test.dart test/notification_settings_screen_test.dart
cd android
.\gradlew.bat --offline --no-daemon --max-workers=2 :app:testStagingDebugUnitTest --tests '*MorningAlarmReceiverTest' --tests '*MorningAlarmPreferencesTest' --tests '*MorningAlarmOccurrenceCalculatorTest' --tests '*LocalNotificationDeliveryTest'
```

固定配布APKの自然な授業日朝通知は実物Pixelで0/3です。上の試験には端末のOS通知到着やタップの実測は含まれません。

## テスト一覧の見出しと文字サイズ

この節の実装は `2880a3991b018954bb32f419311f77149c23a99c`、staging Profile APKのSHA-256は `5c6c25b0d8b85bb1bbbbefd4ca53ebdc26cc080ab29f6ce00e1bd8b917c7e4e3`。上の通常入口の記録は前版 `2ddcd91f…` の実測です。

1. 専用のAndroid 16／API 36エミュレーターを360 dp幅で使用します。通常ランチャーの「見本を試す」から、画面下の「＋」→「資料から予定を見つける」で、試験日より前の締切を持つ架空課題11件のTXTを1回登録します。入力は各課題について `課題名：架空の件数確認 01` と `提出期限：2026-11-27 18:00 JST` の2行を書き、課題名の番号を01から11まで変えます。
2. アプリを終了し、ランチャーから開きます。「課題・テスト」で課題12件・テスト1件・今日締切0件を確認します。標準文字と文字200％の両方で「課題」→「テスト」→「課題」を各1回押すと、選択表示と一覧が切り替わります。読み上げ用の見出しは「終了したテスト（1件）」です。
3. 「テスト」で見出しの「（1件）」がひとまとまりで表示されることを確認します。200％ではタイトルと件数の間に改行が入ります。上部の切替ボタンは標準160×48 dp、200％で160×94 dpでした。課題の「期限切れの課題（12件）」も200％で件数がひとまとまりです。

<img src="assets/local-acceptance/r2-exam-corrected-standard.png" width="380" alt="修正版を標準文字で表示したAndroidエミュレーター。終了したテストの見出しに1件がまとまって表示されている">

修正版の標準文字です。上部の課題12件・テスト1件と、一覧見出しの1件を確認します。

<img src="assets/local-acceptance/r2-exam-corrected-large.png" width="380" alt="修正版を文字200％で表示したAndroidエミュレーター。終了したテストの下の同じ行に括弧つきの1件が表示されている">

修正版の文字200％です。前版では「1」と「件」が別々の行になっていました。修正版の画像では「（1件）」全体を次の行に表示します。

Flutterの追試は、依存取得とDrift生成のあと、`apps/mobile` で実行します。

```powershell
flutter test --no-pub --concurrency=1 test/exam_list_screen_test.dart test/workload_v11_accessibility_test.dart
```

### 実物Pixel 7aでの件数と切り替え

同じAPK `5c6c25b0d8b85bb1bbbbefd4ca53ebdc26cc080ab29f6ce00e1bd8b917c7e4e3` をAndroid 16の実物Google Pixel 7aで通常ランチャーから開きました。見本から「資料から予定を見つける」→「TXT・見本PDFを選ぶ」で上記の架空11件を1回登録し、冷起動して「課題・テスト」を開きました。

| 文字サイズ | 記録時刻（JST） | 今日・テスト・課題 | 各切り替え |
| --- | --- | --- | --- |
| 開始時の標準文字 | 2026-11-29 01:18:49 | 0件・1件・12件 | 1タップ |
| OS設定の最大文字 | 2026-11-29 01:19:33 | 0件・1件・12件 | 1タップ |

両条件で「終了したテスト（1件）」と「期限切れの課題（12件）」を照合しました。最大文字はOSの拡大ボタンが無効になるまで4段階上げ、観測後に同じ4段階を戻しました。設定スライダーの元の画像と復元後の画像は画素が一致しました。貸出は同日01:20:01 JSTに終了しました。

<img src="assets/local-acceptance/r2-5c6-pixel7a-standard-assignments.png" width="380" alt="実物Pixel 7a、開始時。課題タブに今日0件と期限切れの課題12件を表示">

開始時に「課題」を選んだ画面です。今日0件と期限切れ12件が読めます。

<img src="assets/local-acceptance/r2-5c6-pixel7a-standard-exam.png" width="380" alt="実物Pixel 7a、開始時。テストタブに終了したテスト1件を表示">

開始時に「テスト」を1回押した画面です。見出しに「（1件）」がまとまっています。

<img src="assets/local-acceptance/r2-5c6-pixel7a-max-assignments.png" width="380" alt="実物Pixel 7a、OS最大文字。課題タブの今日0件と期限切れの課題12件は数字と単位が一続き">

OS最大文字で「課題」を選んだ画面です。見出しの「（12件）」と集計の「0件」がひとまとまりです。

<img src="assets/local-acceptance/r2-5c6-pixel7a-max-exam.png" width="380" alt="実物Pixel 7a、OS最大文字。テストタブに終了したテストの括弧付き1件を一行で表示">

OS最大文字で「テスト」を1回押した画面です。見出しでは数字と単位が同じ行に収まります。

## 見出し修正版での通常入口の再検証

修正版 `2880a3991b018954bb32f419311f77149c23a99c` のAPK `5c6c25b0d8b85bb1bbbbefd4ca53ebdc26cc080ab29f6ce00e1bd8b917c7e4e3` を、Android 16／API 36の専用エミュレーターに導入しました。以下の通常操作には架空データと試験用の時計を使いました。

| 通常操作 | 同じAPKでの結果 |
| --- | --- |
| ホーム→今日 | 月曜8:10の次の授業10:40〜12:10、A101と10:00締切。14:00では13:50締切が期限超過、17:00締切が期限前 |
| 課題の提出→終了・再起動→取消→終了・再起動 | 提出済みの履歴に同じ課題を再表示。取消後に「今日」の10:00締切へ戻る |
| 時間割の日・週とAndroidホームのウィジェット | 月曜2限を照合し、週の枠から授業詳細へ。ホームの4×4ウィジェットからも同じ授業詳細でA101を確認 |
| 空きコマ計画 | 残90分・最低30分で割付50分・不足40分。13:00〜13:50に予定を追加すると0分／90分。追加を削除して元の予定を12:40までに短縮すると70分／20分。冷起動後も条件と70分／20分を再表示 |
| [資料取り込み](LOCAL_DEMO_SAMPLE_PDF.md#見出し修正版での資料取り込み) | 別PDFの拒否と見本レビューの再開、原文の照合と修正、登録後の冷起動、選択0件の再取込 |

上の各節の手順で同じ架空入力を作れます。空きコマ計画の追加・短縮は主要操作がそれぞれ2回、8回で、条件再入力はどちらも0回でした。題名入力1回と時刻入力方式の切替1回は別集計です。人の所要時間は測定していません。

<img src="assets/local-acceptance/r2-5c6-today.png" width="380" alt="同じ修正版のToday。月曜の次の授業は10時40分から12時10分・A101、その前に10時締切の課題">

ホームから「今日」を開いたときの、次の授業と締切です。

<img src="assets/local-acceptance/r2-5c6-widget-detail.png" width="380" alt="同じ修正版のAndroidホームウィジェットから開いた授業詳細。月曜2限のアルゴリズムとデータ構造Ⅰ、教室A101">

ウィジェットで月曜2限を1回押した先の授業詳細です。

<img src="assets/local-acceptance/r2-5c6-study-plan.png" width="380" alt="同じ修正版の空きコマ計画。残90分、最低30分、13時からの50分を割り付けて40分不足">

残90分と最低30分を入れ、50分の割付と不足40分を確認します。

指定実物Pixel 7aの件数と切り替えは上の節に記録しました。現行APKの実時計による授業日朝通知は未確認です。

## 週ウィジェット改善候補で提出と取消を追試する

ソース `c33c5ae483d7d17525ed3627c9b8a0ab7c5fd45a` の署名候補APK（SHA-256 `2153ea03e1bdf7eac9f008653a4b2bc6a596355c4b59c015e2b0cb24e0df1ed3`）を、Android 16（API 36、x86_64）エミュレーターの通常ランチャーから試しました。[同じ候補の週ウィジェット](LOCAL_ANDROID_OWNER_SHARING_NOTICE.md#44のセルで教室を読む)も確認できます。

1. 初回の「見本を試す」を選び、見本の月曜2限に「アルゴリズムとデータ構造Ⅰ」（10:40〜12:10、A101）を用意します。試験では専用エミュレーターの時計を日本時間の2026年11月30日08:10に設定しました。以下の架空TXTを「追加」→「資料から予定を見つける」→「TXT・見本PDFを選ぶ」から読み、2件を1回だけ登録します。

   ```text
   課題名：Due Before Class
   提出期限：2026-11-30 10:00 JST

   課題名：Evening Report
   提出期限：2026-11-30 17:00 JST
   ```

2. ホームの「今日の予定を見る」で次の授業の時刻・A101と、10:00および17:00の締切を確認します。Todayの「締切」は3件です。Due Before Classの「提出済みを記録」を1回押し、アプリのプロセスを終了して通常ランチャーから起動し直します。Todayの締切は2件になり、Evening Reportの17:00締切と見本の計算量レポートが残りました。

<img src="assets/local-acceptance/android-2153-today-submitted-cold.png" width="380" alt="Androidエミュレーター。提出後の再起動で次の授業は10時40分からA101、Todayの締切は2件。Evening Reportは17時のまま">

3. 「課題・テスト」→「提出済み」を開きます。Due Before Classが10:00締切で「提出後の履歴」に1件あります。課題タブの全課題数は提出済みを含めて3件です。この課題の「提出済み」状態ボタンを押し、「未着手に戻す」を選びます。

<img src="assets/local-acceptance/android-2153-submitted-cold.png" width="380" alt="Androidエミュレーター。提出後の再起動でDue Before Classが10時締切の提出履歴に1件ある">

4. アプリのプロセスをもう一度終了し、通常ランチャーから起動します。Todayは締切3件に戻り、Due Before Classの10:00、Evening Reportの17:00、次の授業の10:40〜12:10・A101を確認できます。「課題・テスト」の全課題数は3件のままです。「今日」に両課題がそれぞれ1件あり、「提出済み」の履歴からDue Before Classは消えました。

<img src="assets/local-acceptance/android-2153-today-reverted-cold.png" width="380" alt="Androidエミュレーター。取消後の再起動でTodayの締切が3件に戻り、Due Before Classの10時、Evening Reportの17時が表示される">

時計を使ったエミュレーター試験です。授業日の自然なOS通知は、固定配布版 `5c6c25b0…` の物理端末試験で確認する項目です。

### 課題一覧の修正候補でTodayと提出履歴の再表示を追試

署名候補 `a8c5b02c…` と同じソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b` のWindows Flutterで、試験時計を2026年11月30日08:10 JSTに設定しました。見本の授業と架空の当日課題2件を入れ、製品画面とファイル保存のSQLiteを使いました。

1. Todayで授業10:40〜12:10・A101を確認し、その授業を押すと同じ授業詳細が開きます。当日締切は10:00と17:00です。10:00の課題の「詳細」→「提出済みを記録」を押します。
2. 画面を閉じてSQLiteを開き直すと、Todayは17:00の1件のみ、課題一覧の「提出済み」には10:00の課題が表示されます。その「詳細」→「未提出に戻す」を押します。
3. もう一度SQLiteを開き直すと、Todayに元の時刻で当日締切2件が表示されます。課題のID・名前・日時は変わらず、重複は0件です。

今回の追試はWindowsのウィジェット試験です。上は先行Android版のプロセス再起動の画像、下の「実物Pixelで提出と取消と作成入口を確かめる」は修正版APKで同じ起動中に操作した記録です。

## Androidで空きコマの消失・復元と採用を確認する

ソース `dec07f3253c3340ee81f480899c8ac7fc86209c2`、署名候補APKのSHA-256は `b9c344c80254cc0ef7df4b906bd4da99c5c2c416db5317a2e36a2e9e5c950ea9` です。Android 16（API 36、x86_64）エミュレーターの通常ランチャーから試しました。実測日は2026年11月29日、日本時間です。

1. 「自分の時間割を作る」から課題 `Plan Sample` を17:50締切で登録します。同じ日に、固定の個人予定 `Plan Fixed Event` を15:00〜17:00で保存します。カレンダーのリスト表示は課題と個人予定の2件です。
2. 課題の「詳細」→「空きコマ計画」で開始14:35、残作業90分を指定します。最低枠を25分にすると、14:35〜15:00と17:00〜17:50の2枠が表示されます。最低30分に戻すと17:00〜17:50だけが残り、割付50分・不足40分です。計画の終了欄は22:00で、候補は課題締切の17:50までです。

<img src="assets/local-acceptance/android-b9c3-planner-two-open-windows.png" width="380" alt="Androidエミュレーター。最低枠25分の確認用設定で14時35分からの25分と17時からの50分が見える">

3. 「別の予定を追加」で17:00〜17:50に `Study Slot Block` を保存します。空きコマ計画に戻ると、割付0分・不足90分になります。「この日の個人予定を編集」でその予定を開き、「この予定を削除」→「削除」。元の17:00〜17:50が候補に戻り、割付50分・不足40分を再表示します。

<img src="assets/local-acceptance/android-b9c3-planner-blocked-allocation.png" width="380" alt="Androidエミュレーター。17時からの50分を個人予定で埋めると割付0分・不足90分">

<img src="assets/local-acceptance/android-b9c3-planner-restored-allocation.png" width="380" alt="Androidエミュレーター。個人予定を削除すると17時からの50分が戻り、不足40分">

4. 「予定に追加」の確認で「戻る」を押した後、カレンダーは初期の2件のままです。同じ枠を選び直して「追加する」を1回押すと、非公開の作業予定 `作業：Plan Sample` が17:00〜17:50に1件増えます。完全終了後に通常ランチャーから起動しても3件で、元の固定予定は15:00〜17:00、課題の締切は17:50です。カレンダー上では課題の期限が17:50〜18:05の行として表示されます。

<img src="assets/local-acceptance/android-b9c3-planner-after-cold.png" width="380" alt="Androidエミュレーターの再起動後。元の固定予定と課題の間に17時から17時50分の作業予定が1件ある">

### 課題一覧の修正候補で計画の採用と再表示を追試

署名候補 `a8c5b02c…` と同じソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b` のWindows Flutterで、実際の課題詳細から「空きコマ計画」を開き、ファイルに保存したSQLiteで確認しました。試験日時は2026年11月29日10:35 JSTです。

1. 13:50締切の架空課題と11:00〜13:00の固定予定を用意します。残作業は未設定から90分に設定します。最低枠25分では10:35〜11:00と13:00〜13:50の2枠、割付75分・不足15分。最低30分では後者だけになり、割付50分・不足40分です。
2. 計画から13:00〜13:50に別の個人予定を追加すると割付0分・不足90分です。その予定を削除すると割付50分・不足40分に戻ります。
3. 50分枠の「予定に追加」で「戻る」を押すと、保存済みの予定に変化はありません。再度開いて「追加する」を押すと、13:00〜13:50の非公開作業予定が1件だけ増えます。SQLiteを閉じて開き直し、元の予定、追加した予定、残90分・最低30分が保持されることを確認しました。採用した予定で50分枠が埋まるため、再表示した計画の割付は0分・不足90分です。

上の画像は先行のAndroidエミュレーター試験です。今回の結果はWindowsのウィジェット試験です。

## カレンダーの表示切替を狭い画面で読む

署名候補APK `b9c344c80254cc0ef7df4b906bd4da99c5c2c416db5317a2e36a2e9e5c950ea9` のAndroidエミュレーターでは、標準文字のカレンダーで「リス」と「ト」に分かれて表示されました。

<img src="assets/local-acceptance/calendar-modes-before-android.png" width="380" alt="変更前のAndroidエミュレーター。選択中のリストがリスとトの2行に分かれる">

候補ソース `e77598791d30237099d6afc8f6ca7b6a5ec3ec8c` では、表示切替を文字の幅に合わせ、場所が足りない場合は語全体を次の行に配置します。Windows上のFlutterで標準文字・360 dpと、文字200％・320 dpのカレンダーを確認しました。どちらも「リスト」が1行で、選択中はチェックが付きます。

<img src="assets/local-acceptance/calendar-modes-after-standard.png" width="380" alt="変更後のWindows Flutter、360 dpの標準文字。月・週・日・リストが横に並び、リストに選択のチェックが付く">

<img src="assets/local-acceptance/calendar-modes-after-large.png" width="380" alt="変更後のWindows Flutter、320 dpで文字200％。リストのボタン全体が次の行に移り、語は1行で読める">

「日」を選ぶと当日の予定に切り替わり、「リスト」で今後の一覧に戻ります。アクセシビリティツリーでは4つの名前と選択状態を確認しました。追試は `apps/mobile` で実行します。

```powershell
flutter test --no-pub test/calendar_screen_test.dart `
  test/calendar_visibility_screen_test.dart test/personal_study_plan_sheet_test.dart
```

このソースから生成した署名候補APKのSHA-256は `f323d74c19fdd165346b281106331911dc82d304e00331d1a71f64a7386bedff` です。ARM64・x86_64、署名v2、通常ランチャーの宣言、同梱601項目を確認しました。

同じ候補ソースのWindows Flutterローカル回帰は147ファイルで882件成功、既存スキップ3件でした。対象一覧はリポジトリ直下で `python scripts/run_flutter_local_tests.py --list` を実行すると確認できます。専用バックエンドの認証情報を使う接続試験24ファイルは別工程です。

前の署名候補との展開内容の照合では601項目中592項目が一致しました。Androidマニフェスト、DEX 24項目、見本PDFの内容は同一です。差はDartアプリ本体2項目、Material Iconsフォント1項目、GNU build IDのみが変わったJNIライブラリ6項目です。

### 実物Pixelで当日の予定を切り替える

2026年11月29日、同じ署名候補を実物Pixel 7a（Android 16／API 36、1080×2400 px、420 dpi）に入れ、通常ランチャーで起動しました。画面幅は実測値で約411 dpです。

1. 「自分の時間割を作る」で開始し、カレンダーの「予定を追加」で当日09:00〜10:00の `SampleFinishedClass` と19:00〜20:00の `SampleUpcomingClass` を保存します。試験時は1件が終了し、もう1件は開始前でした。
2. 月・週・日では2件、リストでは19:00開始の1件を確認します。各モードは1タップで切り替わり、チェックと対象期間の見出しが更新されました。OSの文字サイズを最大まで上げた場合も「リスト」は1行でした。

<img src="assets/local-acceptance/physical-pixel7a-calendar-start-day.png" width="380" alt="実物Pixel 7aの開始時の文字サイズ。日を選ぶと9時と19時の予定2件が見える">

<img src="assets/local-acceptance/physical-pixel7a-calendar-start-week.png" width="380" alt="実物Pixel 7aの開始時の文字サイズ。週を選ぶと11月23日から29日の範囲と予定2件が見える">

<img src="assets/local-acceptance/physical-pixel7a-calendar-max-day.png" width="380" alt="実物Pixel 7aのOS最大文字。日が選択されており、同じ2件が表示される。リストのボタン名は1行で読める">

<img src="assets/local-acceptance/physical-pixel7a-calendar-max-list.png" width="380" alt="実物Pixel 7aのOS最大文字。リストに切り替えると開催前の19時の予定1件になる">

3. 文字サイズを戻し、文字と表示サイズの両スライダーが開始時と画素一致することを確認しました。アプリを終了し、ランチャーのアイコンから開き直すと、リストで19:00開始の1件、日で2件が再表示されました。

<img src="assets/local-acceptance/physical-pixel7a-calendar-cold-list.png" width="380" alt="実物Pixel 7aの再起動後。リストの1件と19時から20時の時刻が残る">

実物の選択状態は画面で確認しました。Appiumからアプリのアクセシビリティツリーを取得できたのは予定入力中までで、カレンダー表示切替のツリーは未取得です。320 dp・文字200％のツリーの結果は上のWindows Flutter試験です。端末は13:09:33 JSTに返却し、無料残量87分から76分、超過と追加支出は0でした。

### 下部の「課題」「テスト」を語ごとに読む

同じ実物Pixel 7aの開始時の文字設定では、候補 `f323d74c` の下部タブで「課題・テスト」の最後の「ト」だけが次の行に移りました。端末の開始時の倍率は取得していません。

<img src="assets/local-acceptance/physical-pixel7a-workload-label-before.png" width="380" alt="修正前の実物Pixel 7aの下部タブ。課題・テストの末尾のトだけが次の行に落ちている">

次の実装では、タブの幅と文字の大きさから表示に必要な幅を見積もり、収まらないときは「課題」と「テスト」をそれぞれ一行に置きます。Windows Flutterの411 dp・文字115％の試験で、両方の語がそれぞれ一行に収まり、タブを押すと課題画面へ遷移することを確認しました。

追試用はソース `fe29ebc2f87acbd453587a9aec195b2b6ef6b2bf`、署名候補APKのSHA-256は `5ff3f917891bc27fe46b84823d293efda41bd9a2b4dc25a1628632999324ea83` です。[READMEのStaging手順](../README.md#検証した候補をクリーン取得から再現する)では取得するコミットをこのソースに変更し、ビルドに `--split-debug-info <リポジトリ外の出力先>` を追加します。候補はARM64とx86_64、署名v2、通常ランチャーで、別ハッシュのAndroid実測は上に記録しています。

同じソースのWindows Flutterでローカル回帰147ファイルを実行し、884件成功、既存スキップ3件でした。接続試験は別工程です。先行APK `f323d74c` と展開内容を比較すると601項目中593項目が一致し、残りは両ABIのDartアプリ本体2項目と、GNU build IDだけが異なるJNIライブラリ6項目でした。

```powershell
flutter test --no-pub test/mvp_scaffold_phase41_test.dart `
  test/academic_shell_v11_test.dart test/academic_journey_v11_test.dart
```

#### 実物Pixelで開始時・中間・最大の文字を確認する

2026年11月29日、同じ署名候補 `5ff3f917` を実物Pixel 6 Pro（Android 16／API 36、1440×3120 px、560 dpi、約411 dp）に入れ、通常ランチャーから「見本を試す」で起動しました。文字スライダーは開始時が左から2番目、中間は先行Pixelと同じ左から3番目、最大は右端です。実機の倍率は読み取っていません。

1. 開始時は「課題・テスト」が1行です。ホームから下部タブを1回押すと「課題・テスト」が開き、課題とテストは各1件、今日の締切は0件です。

<img src="assets/local-acceptance/physical-pixel6pro-workload-start-tab.png" width="380" alt="実物Pixel 6 Proの開始時の文字。下部の課題・テストは1行で、ホームが選択されている">

2. Androidの「ユーザー補助」→「表示サイズとテキスト」で文字だけを左から3番目にします。カレンダーで「課題」と「テスト」が1行ずつ並び、タップ後は青い選択表示が課題のタブへ移ります。

<img src="assets/local-acceptance/physical-pixel6pro-workload-mid-tab.png" width="380" alt="実物Pixel 6 Proの文字スライダー左から3番目。カレンダーが選択され、課題とテストは語ごとに1行">

<img src="assets/local-acceptance/physical-pixel6pro-workload-mid-assignment.png" width="380" alt="実物Pixel 6 Proの中間の文字設定。課題画面に移り、下部の課題とテストには選択表示。課題1件、テスト1件、今日0件">

3. 文字スライダー右端でも両語の表示と1タップの遷移を再確認します。画面上部で「テスト」を1回押すと一覧が切り替わり、「終了したテスト（1件）」が表示されます。「1件」はまとまって読めます。

<img src="assets/local-acceptance/physical-pixel6pro-workload-max-assignment.png" width="380" alt="実物Pixel 6 ProのOS最大文字。課題は1件、今日の締切は0件。下部の課題とテストは各1行">

<img src="assets/local-acceptance/physical-pixel6pro-workload-max-exam.png" width="380" alt="実物Pixel 6 ProのOS最大文字。テストが選択され、終了したテスト1件が表示される">

選択表示と件数は実機画像で照合しました。機器からアプリのアクセシビリティツリーは取得できていません。文字と表示サイズのスライダーが開始時と画素一致したことを確認し、13:48:15 JSTに返却しました。無料枠は64分から58分、超過と追加支出は0でした。

### 大きい文字で期限切れと追加ボタンを別々に操作する

上の実物Pixel画像では、文字が最大のときに青い「＋」が最初の課題の「期限切れ」表示を覆いました。Windows Flutterで同じ見本課題を411×891 dp、文字200％で開くと、初期表示のバッジは一覧のすぐ下にあり、46 dpスクロールした位置で重なりました。実物Pixelのフォント倍率は未測定です。

<img src="assets/local-acceptance/windows-assignment-add-before-overlap.png" width="380" alt="修正前のWindows Flutter。46 dpスクロールすると追加のプラスが期限切れの文字を覆っている">

目安として、各要素の画面上の縦範囲を表に示します。座標の単位はdpです。表の「未描画」は、この位置の表示範囲に項目が入っていない状態です。

| 版と位置 | 一覧の下端 | ＋ | 期限切れの文字 | 提出ボタン |
| --- | ---: | ---: | ---: | ---: |
| 修正前・初期 | 739 | 683〜739 | 742〜772（画面外） | 1046〜1105（画面外） |
| 修正前・46 dpスクロール | 739 | 683〜739 | 696〜726 | 1000〜1059（画面外） |
| 修正前・末尾 | 739 | 683〜739 | 238〜268 | 542〜601 |
| 修正後・初期 | 666 | 691〜747 | 未描画 | 未描画 |
| 修正後・末尾 | 666 | 691〜747 | 165〜195 | 469〜528 |

修正前は重なった部分を押すと追加メニューが開きました。修正後は、大きい文字の課題一覧で＋を一覧の外に置き、初期位置・46 dpスクロール・末尾のいずれでも重なりを解消しました。末尾からバッジの状態メニューを開き、提出→「元に戻す」で課題が再表示されることを確認しました。＋からは従来の追加メニューを開き、「課題を追加」で作成画面へ進めます。

<img src="assets/local-acceptance/windows-assignment-add-after-footer.png" width="380" alt="修正後のWindows Flutterの一覧末尾。期限切れ、提出ボタン、一覧外の追加ボタンが重ならず見える">

`apps/mobile` で次を実行すると、初期位置・短いスクロール・末尾でのタップ判定と、状態変更・提出取消・作成先を追試できます。

```powershell
flutter test --no-pub test/assignment_list_screen_test.dart
```

Windows Flutterの関連39件が成功し、ローカル回帰147ファイルで885件成功、既存スキップ3件でした。対象3ファイルの静的解析に指摘はありません。接続試験は別工程です。

修正後のソースは `fcc48ef046cdfecfea43db3901a57ff7a4fc369b`、署名候補APKのSHA-256は `a8c5b02c4fc0427de5541add240511223999a2b0c6d07d30215565577ff4c134` です。[READMEのStaging手順](../README.md#検証した候補をクリーン取得から再現する)でこのソースを取得し、ビルドに `--split-debug-info <リポジトリ外の出力先>` を追加します。上の実物Pixel結果は修正前の候補 `5ff3f917` の記録です。修正後の実物Pixelの結果は次の節に示します。

#### 固定配布版のソースでも重なりを確認する

固定配布版 `5c6c25b0…` のソース `2880a3991b018954bb32f419311f77149c23a99c` を使い、同じ架空課題を Windows Flutter の411×891 dp、文字200％で開きました。「未提出」で46 dpスクロールすると、バッジは一覧の表示領域外でした。64 dpでは「期限切れ」の文字と＋が35.0×13.4 dp重なり、その範囲の中央を押すと追加メニューが開きました。一覧末尾ではバッジと提出ボタンの両方を押せました。この測定は固定配布版と同じソースのウィジェット試験です。

修正版 `fcc48ef…` を同条件で比較し、初期位置、64 dpを含む46〜160 dpの8点、一覧末尾で、一覧下端と＋の上端の間隔は25 dpでした。バッジと＋の交差は全点で0です。次節に修正版APK `a8c5b02c…` の実物Pixelでの操作を示します。

#### 実物Pixelで提出と取消と作成入口を確かめる

配布候補を非公開で登録し、配布先から取得したAPKのSHA-256が上記 `a8c5b02c…` と一致することを確認しました。実物のPixel 6 Pro／Android 16（API 36）で、画面は1440×3120 px・560 dpi（幅約411 dp）です。Androidの文字サイズをスライダーの最大まで上げ、数値の倍率は未測定です。

1. ランチャーから起動し、「見本を試す」→「課題・テスト」を開きます。「期限切れの課題（1件）」で初期位置と少しスクロールした位置を確認します。赤い「期限切れ」は読めて、青い＋は一覧の下にあります。

   <img src="assets/local-acceptance/physical-pixel6pro-assignment-footer-short-scroll.png" width="380" alt="Pixel 6 ProのOS最大文字。短くスクロールした後の期限切れバッジと一覧の下の追加ボタン">

2. 一覧末尾で、架空の「計算量レポート」（7/3 23:59）の「提出済みを記録」を押します。未提出の一覧が空になり、「提出済み」で同じ課題を確認できます。

   <img src="assets/local-acceptance/physical-pixel6pro-assignment-footer-submitted.png" width="380" alt="Pixel 6 Proで計算量レポートの提出を記録した直後。未提出一覧が空になり、元に戻すが表示されている">

3. 提出の通知にある「元に戻す」を押して「未提出」に切り替えます。同じ課題1件が再表示され、締切と提出ボタンも元どおりです。

   <img src="assets/local-acceptance/physical-pixel6pro-assignment-footer-restored.png" width="380" alt="Pixel 6 Proで提出を取り消した後の計算量レポート。締切は7月3日23時59分で提出ボタンが表示されている">

4. 一覧の下の＋から「課題を追加」を選びます。「課題を作成」の課題名と締切の入力欄を確認します。この手順の終了点は作成画面です。

   <img src="assets/local-acceptance/physical-pixel6pro-assignment-footer-create.png" width="380" alt="Pixel 6 Proで追加ボタンから開いた課題作成画面。課題名と必須の締切を入力できる">

実機のタップと表示を目視で照合しました。端末の文字サイズと表示サイズは開始時と終了前のスライダー画像が画素一致しました。2026年11月29日14:31:19 JSTに1台を返却し、稼働0、無料枠58分から53分、超過0分、追加0円を確認しました。

## 実物Pixelで資料の締切から作業予定まで追う

署名APK `a8c5b02c4fc0427de5541add240511223999a2b0c6d07d30215565577ff4c134`（ソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b`）の登録先から取り直し、同じSHA-256を確認しました。実物Pixel 6 Pro／Android 16（API 36）、1440×3120 px／560 dpiで、通常ランチャーから「自分の時間割を作る」を選びました。実測は2026年11月29日、日本時間です。

1. 予定0件から「追加」→「資料から予定を見つける」→「TXT・見本PDFを選ぶ」で、次のUTF-8 TXTを開きます。原文欄の19:50と「未定」を照合します。「すべて選択」を押しても登録対象は1件で、期限未定の課題は選ばれません。「選択した1件を登録」を押し、登録の表示も1件です。

   ```text
   課題名：資料確認の架空レポート
   提出期限：2026-11-29 19:50 JST

   課題名：締切未定の架空レポート
   提出期限：未定
   ```

   <img src="assets/local-acceptance/physical-pixel6pro-student-flow-undated.png" width="380" alt="実物Pixelの資料レビュー。原文が未定の課題は期限未確定で、チェックされていない">

2. 「課題一覧を見る」→登録した課題の「詳細」→「空きコマ計画」。残作業90分、最低30分、開始19:00、終了22:00にします。締切までの19:00〜19:50に50分を割り付け、不足40分と表示されます。

   <img src="assets/local-acceptance/physical-pixel6pro-student-flow-plan.png" width="380" alt="実物Pixelの空きコマ計画。残90分・最低30分で19時から19時50分を割り付け、不足40分と表示">

3. 「予定に追加」→確認の「戻る」を押します。カレンダーの「リスト」は19:50締切の課題1件です。同じ確認を開き直し、非公開で19:00〜19:50と表示されていることを読んで「追加する」を押します。「作業時間を予定に追加しました」と表示され、同じ課題の作業予定が1件増えました。

   <img src="assets/local-acceptance/physical-pixel6pro-student-flow-cancel.png" width="380" alt="実物Pixelで追加を取り消した後のカレンダー。19時50分締切の課題だけが1件表示される">

4. アプリを完全終了し、ランチャーから開きます。カレンダーの「リスト」で作業予定19:00〜19:50と課題の2件、課題詳細で締切19:50を確認しました。カレンダー上の19:50〜20:05は締切行の表示です。期限未定の課題と、重複した作業予定はありませんでした。

   <img src="assets/local-acceptance/physical-pixel6pro-student-flow-cold.png" width="380" alt="実物Pixelの再起動後のカレンダー。作業予定19時から19時50分と、同じ課題が計2件">

   <img src="assets/local-acceptance/physical-pixel6pro-student-flow-source.png" width="380" alt="実物Pixelの再起動後の課題詳細。同じ架空課題の締切が11月29日19時50分">

端末の文字・表示設定を操作せず、投入した架空TXTをDownloadsからゴミ箱に移してホームへ戻しました。15:46:55 JSTに貸出を返却し、稼働0、無料枠49分から40分、超過0分、追加0円を確認しました。

## カレンダーで締切と作業時間を読む

WindowsのFlutterで、製品のカレンダー画面を同じ架空データ・411×950 dp・標準文字で比較しました。変更前は上の実機試験と同じソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b`、変更後は `e62c19c269cbd6d8f7c5d06df568425cf4489f65` です。日付の試験は日本時間のテスト用時計を使います。

1. 11月29日17:00、カレンダーの「リスト」を開きます。変更前の「資料確認の架空レポート」は19:50から20:05までの予定に見えていました。変更後は「締切 19:50」と表示されます。作業予定は19:00〜19:50、授業は18:00〜18:50・A101のままです。

   <img src="assets/local-acceptance/windows-calendar-deadline-before-list.png" width="380" alt="変更前のWindows Flutterリスト。架空レポートの締切が19時50分から20時05分までの時間帯で表示される">

   <img src="assets/local-acceptance/windows-calendar-deadline-after-list.png" width="380" alt="変更後のWindows Flutterリスト。課題は締切19時50分、作業予定は19時から19時50分、授業は18時から18時50分とA101">

2. 同じ日の「日」を開くと「夜の架空レポート」が「締切 23:59」で表示され、11月30日0:00の課題は表示されません。

   <img src="assets/local-acceptance/windows-calendar-deadline-after-previous-day.png" width="380" alt="変更後のWindows Flutterの11月29日の日表示。夜の架空レポートの締切23時59分が残っている">

3. テスト用時計を11月30日0:00にした状態でカレンダーを開き、「日」を選びます。変更前は11月29日23:59の課題が翌日の表示にも含まれました。変更後は前日の課題が消え、翌日の「締切 0:00」と「締切 11月30日（時刻指定なし）」が表示されます。23:50〜0:10の通常予定は両日に残ります。

   <img src="assets/local-acceptance/windows-calendar-deadline-before-next-day.png" width="380" alt="変更前のWindows Flutterの11月30日の日表示。11月29日23時59分の締切が翌日0時14分まで続くように表示される">

   <img src="assets/local-acceptance/windows-calendar-deadline-after-next-day.png" width="380" alt="変更後のWindows Flutterの11月30日の日表示。前日の締切はなく、日をまたぐ予定、0時締切、時刻指定なしの締切の3件がある">

変更後のソースをクリーンに取得し、Flutter 3.44.4／Dart 3.12.2で次を実行します。出力先の `build/calendar-deadline-symbols` はローカル作業用です。

```powershell
git switch --detach e62c19c269cbd6d8f7c5d06df568425cf4489f65
cd apps/mobile
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter analyze --no-pub
flutter test --no-pub test/calendar_screen_test.dart
flutter build apk --no-pub --flavor staging --profile --target-platform android-arm64,android-x64 --split-debug-info build/calendar-deadline-symbols --dart-define=APP_ENV=local --dart-define=APP_DEMO_MODE=true --dart-define=APP_DEMO_FIRST_USE=true --dart-define=APP_DEEP_LINK_SCHEME=unischedule-staging
```

Windowsの通常ルーターをホームから開き、ディスク上の架空SQLiteを閉じて開き直し、下部の「カレンダー」→「日」を11月29日と30日の各テスト用時計で操作しました。締切19:50、作業予定19:00〜19:50、23:59と翌日0:00の所属日、時刻指定なし、日をまたぐ通常予定を確認しました。静的解析に指摘はなく、共有ドメインの既存カレンダー試験は3件通過しました。リポジトリ直下で `python scripts/run_flutter_local_tests.py` を実行し、ローカル試験147ファイルで886件通過・既存スキップ3件でした。接続専用の24ファイルは別工程です。GitHubからクリーンに取得し直した作業ツリーのカレンダー試験も10件通過しました。

署名候補のAPK SHA-256は `03dcdbd925035ebaa1ba467cab6bd05e3a92383eeb9fb277abf712d9b187e1e4` です。署名v2、ARM64／x86_64、`Uni Schedule (Staging)` の通常ランチャー定義を確認しました。上の比較はWindows Flutterです。以下で新候補をAndroidエミュレーターでも追試しました。実物Pixelの操作記録は上の旧版 `a8c5b02c…` のものです。

### Androidエミュレーターで追加の取消と再起動を確かめる

署名候補 `03dcdbd9…` をAndroid 16（API 36）のローカルエミュレーターに導入し、端末内のAPKが同じSHA-256であることを確認しました。既存の時計設定を使いました。図は1080×2400 pxのアプリ画面を必要な範囲だけ切り出したものです。

1. ランチャーから「Uni Schedule (Staging)」を開き、「自分の時間割を作る」を選びます。締切が日本時間11月29日19:50の架空課題 `Synthetic Report` を1件保存します。19:00前に、課題の「詳細」→「空きコマ計画」で残り90分・最低30分、開始19:00・終了22:00を選ぶと、19:00〜19:50を50分割り付け、不足40分と表示されます。別の日に試す場合は、同じ条件で試せる将来の日付を選びます。

   <img src="assets/local-acceptance/android-avd-calendar-deadline-plan.png" width="380" alt="Android 16エミュレーターの空きコマ計画。19時から19時50分を50分割り付け、不足40分">

2. 「予定に追加」→「戻る」を押して確認を閉じます。「カレンダー」→「リスト」は1件で、課題に「締切 19:50」と表示されます。

   <img src="assets/local-acceptance/android-avd-calendar-deadline-cancel.png" width="380" alt="Android 16エミュレーターで追加を取り消したカレンダー。締切19時50分の課題だけが1件">

3. 同じ確認を開き直し、「追加する」を押します。作業予定が1件増えます。アプリを完全終了してランチャーから開き、「カレンダー」→「リスト」で「作業：Synthetic Report」19:00〜19:50と課題「締切 19:50」が各1件、合計2件のままです。

   <img src="assets/local-acceptance/android-avd-calendar-deadline-cold.png" width="380" alt="Android 16エミュレーターの再起動後。19時から19時50分の作業予定と、締切19時50分の課題が各1件">

日付をまたぐ課題の追試は上のWindowsの記録にあります。署名候補の授業日の自然な朝通知は未測定です。
