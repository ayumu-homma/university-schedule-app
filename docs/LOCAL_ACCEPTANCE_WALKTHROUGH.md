# Uni Scheduleを架空データで追試する

今回の候補ソースは `7aa44bb2ba9463f4a76ea0a27d905e18d9adef57` です。空きコマ計画とAndroid遷移を含みます。掲載画像の取得環境とAPKは各場面に記載しています。検証結果と残件は [PROJECT_STATE.md](PROJECT_STATE.md) を参照してください。

## 準備

Flutter 3.44.4、Dart 3.12.2、JDK 21、Android SDKを用意します。Android API 36のエミュレーターまたはAndroid実機で、[READMEの staging / local demo 手順](../README.md#最短のローカルデモ)からAPKをビルドします。テストする端末を選び、アプリを開いて架空のメールアドレスで入ります。デモのサインインは端末内で処理されます。

新しく取得したチェックアウトで、試験対象のソースに揃えます。画像付き手順書は、このコマンドを実行する前のブランチで読めます。

```powershell
git clone --branch codex/uni-schedule-acceptance-20261128 https://github.com/ayumu-homma/university-schedule-app.git
Set-Location university-schedule-app
git switch --detach 7aa44bb2ba9463f4a76ea0a27d905e18d9adef57
git rev-parse HEAD
git status --short
```

表示されたコミットが試験対象と一致し、作業ツリーが空であることを確認します。インストール前に `Get-FileHash -Algorithm SHA256` でビルドしたAPKのSHA-256を記録します。ローカルの再ビルドは署名やビルド設定によって掲載したAPKと異なることがあります。

実機試験と同じ `staging` / Profile / local demo でビルドする場合は、READMEの依存取得と生成を済ませ、`apps/mobile` から次を実行します。出力は `build/app/outputs/flutter-apk/app-staging-profile.apk` です。

```powershell
flutter build apk --flavor staging --profile --target-platform android-arm64,android-x64 `
  --split-debug-info "$env:TEMP/uni-schedule-profile-symbols" `
  --dart-define=APP_ENV=local `
  --dart-define=APP_DEMO_MODE=true `
  --dart-define=APP_DEEP_LINK_SCHEME=unischedule-staging
```

試験記録に、ソースのコミット、APKのSHA-256、AndroidのAPIレベル、エミュレーターか実機か、操作、期待結果、実測を書きます。画面を撮る場合は、対象のアプリ表示と該当する合成通知を使います。カーソルやタップ強調を表示しない設定で撮影し、原寸と360px幅で表示とメタデータを確認します。

## 通常の操作

| 場面 | 操作 | 合格条件 |
|---|---|---|
| 朝の通知と教室 | 設定の通知から朝の確認アラームをテストし、Androidの通知で「Todayを確認」を選ぶ。時間割を開き、日・週表示と対象授業の詳細を確認する | Todayへ遷移する。架空の「アルゴリズムとデータ構造Ⅰ」の教室は日表示・週表示・授業詳細でA101 |
| 提出と取消 | 架空の課題「Study Plan Sample」を作り、詳細で「提出済みを記録」。アプリを終了して開き直し、提出済み一覧で同じ課題を確認する。状態を未着手に戻し、再起動後に未提出一覧を開く | 提出後は提出済み履歴に1件。取消後は未提出一覧に1件。デモでログイン画面が出た場合は同じ架空メールを使用する |
| 自分の空きコマ計画 | 同じ日の10:35を開始、13:50を締切とし、11:00〜13:00の固定予定を登録。課題詳細の「空きコマ計画」でその日を選び、残作業時間90分、最低作業枠30分を入力する | 表示は割付50分・不足40分。13:00〜13:50も予定でふさぐと割付0分・不足90分。候補を追加して確認するまで、カレンダーに作業予定は作成されない |
| 資料の候補確認 | 資料取り込みで「合成資料で試す（デモ）」を選び、根拠と日時を確認する。必要な候補を編集し、不要なものを除いて登録する | 確定した候補だけが課題・試験に現れる。実資料の抽出は別の試験として記録する |
| 共有と再同期 | ローカルSupabaseに架空の2アカウントを用意し、閲覧者側の応答で同じ予定を4段階確認する。切断中の個人予定編集を復帰後に再送する | 非公開は0件。予定ありのみは時間帯を取得でき、元タイトル・教室・詳細は含まれない。タイトルまでは時間帯とタイトルを取得できる。詳細までで教室と詳細が加わる。再送後の予定は1件 |

Debug版の「10秒後にテスト」はAndroid内のテスト通知を配送する操作です。通常の時刻設定や物理端末の配送は、それぞれの環境で別に観測します。

### Pixel実機で通常の朝通知を追試する

1. 同じAPKをPixelに入れ、ローカルデモを通常起動します。追加メニューの「授業を追加」から、架空の「土曜サンプル実習」を曜日「土」、時限「5限」、教室「A101」で保存します。土曜5限は16:20〜17:50（日本時間）です。保存直後の授業詳細でも土曜5限とA101を確認します。
2. 端末の時刻は自動設定にし、タイムゾーンは日本時間に固定します。アプリの設定の「通知」から「朝の確認アラーム」を有効にします。曜日に「土」を含め、授業開始より前の未来時刻を指定します。端末の通知許可と画面の「次回」が、意図した土曜の日時になっていることを確認します。
3. ホーム画面に戻り、設定した時刻の通知を待ちます。通知の「Todayを確認」からTodayを開き、架空授業と教室A101を確認します。授業カードを開いて授業詳細の教室も照合します。
4. 同じ端末とAPKで3回行います。「次回」の予定時刻、通知が表示された時刻、Todayの授業時刻と教室、授業詳細の教室を各回で記録してから、異なる未来時刻を次の回に保存します。「次回」が翌朝なら、実際の翌朝まで待ちます。合格条件は3回とも通常の予約から通知が出て、Todayと授業詳細でA101を確認できることです。

予約時刻にどの程度近く届くかを追試する際は、設定の「端末の許可状態」で「時刻精度」を記録します。「おおよその時刻（通知フォールバック）」と表示された場合は、Androidが配送を遅らせる場合があります。「正確なアラーム設定を開く」から端末の許可を変更できます。

### Google Pixel 7a実機・Android 16 / API 36の実測

通常のローカルデモを、SHA-256 `324257c9f27bda78cd5dc1e3eebaa336d42da0381f48e43f6a6542866e5c7f20` の同じProfile APKで試しました。同じ貸出端末で自動時刻・日本時間固定とし、土曜の授業開始前に測定しました。

「正確なアラーム」を許可してから、各回の結果を記録した後に次の時刻を通常設定で予約しました。3回ともホーム画面にOS通知が表示され、「Todayを確認」から土曜サンプル実習16:20〜17:50・A101と、同じ授業詳細の土曜5限・A101を確認しました。

| 予約時刻（JST） | 観測期限 | 通知の最初の実機確認 | 結果 |
|---|---|---|---|
| 12:17 | 12:22 | 12:17:02 | Todayと授業詳細まで一致 |
| 12:25 | 12:30 | 12:25:05 | Todayと授業詳細まで一致 |
| 12:33 | 12:38 | 12:33:05 | Todayと授業詳細まで一致 |

実機の画面は、通知の「Todayを確認」を押した直後と、その授業カードを押した直後です。

<img src="assets/local-acceptance/pixel7a_physical_today.png" width="360" alt="Pixel 7a実機で通知から開いた今日。次の授業は土曜サンプル実習、16時20分から17時50分、教室A101">
<img src="assets/local-acceptance/pixel7a_physical_course.png" width="360" alt="Pixel 7a実機の授業詳細。土曜サンプル実習、土曜5限、A101">

先行Profile APK `1b15db19527be2de488e825fd2563cbc853309a87607e454df3e16a3f5d0694b` でも、同じ実機条件と架空授業で試験しました。「おおよその時刻」の初回は、11:08の予約に対し、観測期限11:13を過ぎた11:13:32に通知を確認したため、時刻の条件は不合格でした。正確なアラームを許可してからの3回は、次のとおりです。

| 予約時刻（JST） | 通知の最初の実機確認 | 結果 |
|---|---|---|
| 11:23 | 11:23:07 | Todayと授業詳細まで一致 |
| 11:31 | 11:31:04 | Todayと授業詳細まで一致 |
| 11:39 | 11:39:05 | Todayと授業詳細まで一致 |

## 画面と実測

### Android API 36エミュレーターのローカルデモ

通知のテスト配送と空きコマ計画の準備画面には、`staging` のDebugビルドを使いました。そのAPKのSHA-256は `faf38542c0cf027c05440965628cf4306f43fef0afd1fb4032da20a317da3907` です。提出・取消・再表示、資料候補、空きコマ計画の結果画面は、配布候補のProfile APKで確認しました。

**週ウィジェットから授業詳細まで**。配布候補のProfile APKで、Androidホームの「ウィジェット」から週時間割を追加しました。月曜2限の科目を押すと、授業詳細に「アルゴリズムとデータ構造Ⅰ」と教室A101が表示されました。

<img src="assets/local-acceptance/emulator_week_widget_release.png" width="360" alt="Androidホームの週時間割ウィジェット。月曜2限に科目の枠がある">

<img src="assets/local-acceptance/emulator_week_widget_course_release.png" width="360" alt="ウィジェットから開いた配布候補の授業詳細。アルゴリズムとデータ構造Ⅰ、月曜2限、A101">

**テンプレートと繰り返し**。火曜1限の空き枠から授業検索を開き、同じ架空大学の「Academic English」をコピーしました。火曜1限・B203が表示され、授業詳細にテンプレートからのコピーと表示されました。毎日14:00〜15:00の架空ルーティン3回のうち11月29日だけ予定名を変更すると、アプリを再起動しても11月28日・30日は元のままでした。

**通知から教室まで**。試験時刻を11月30日（月）朝に設定します。通知の「Todayを確認」を選ぶと、Todayに次の授業が10:40〜12:10・A101と表示されます。授業カードを選ぶと、授業詳細にもA101が表示されます。

<img src="assets/local-acceptance/emulator_morning_notice.png" width="360" alt="Androidの朝の確認テスト通知。右端にTodayを確認ボタン">
<img src="assets/local-acceptance/emulator_today_room.png" width="360" alt="Todayの次の授業は10時40分から、教室はA101">
<img src="assets/local-acceptance/emulator_today_course.png" width="360" alt="アルゴリズムとデータ構造Ⅰの授業詳細。月曜2限、A101">

**提出・取消・再表示**。後続のProfile APK（SHA-256 `324257c9f27bda78cd5dc1e3eebaa336d42da0381f48e43f6a6542866e5c7f20`）で、提出を記録してからアプリを冷起動し、「提出後の履歴」1件を確認しました。状態のメニューから「未着手に戻す」を選び、画面の反映を確認してから再び冷起動しました。同じ課題が「今週中」の未着手に戻りました。

<img src="assets/local-acceptance/emulator_assignment_submitted.png" width="360" alt="架空課題の詳細に提出済みと表示">
<img src="assets/local-acceptance/emulator_assignment_submitted_reopened.png" width="360" alt="再起動後、提出後の履歴に架空課題が1件">
<img src="assets/local-acceptance/emulator_assignment_cancel_action.png" width="360" alt="提出済み課題の状態メニューに未着手に戻す操作">
<img src="assets/local-acceptance/emulator_assignment_unsubmitted_reopened.png" width="360" alt="取消して再起動後、今週中の同じ架空課題が未着手">

**資料候補の日付修正と確定**。同じProfile APKで、端末のファイル選択から架空のTXTを読み込みました。模擬抽出のレポート期限8月20日を資料の8月21日に修正し、日時を確認できないワークシートを除外しました。残りの2件を登録し、通常ランチャーで開き直した後も、同じレポートの締切は8月21日23:59でした。

<img src="assets/local-acceptance/emulator_document_date_edit.png" width="360" alt="Androidエミュレーターの候補編集で、レポートの期限を8月21日に修正">
<img src="assets/local-acceptance/emulator_document_confirmed.png" width="360" alt="Androidエミュレーターの登録完了。選択した2件の登録と、除外したワークシートを表示">
<img src="assets/local-acceptance/emulator_document_reopened.png" width="360" alt="通常ランチャーで開き直した架空レポートの編集画面。締切は8月21日23時59分">

**空きコマ計画**。架空の締切13:50までの空きは10:35〜11:00と13:00〜13:50です。残90分、最低30分で計算すると、13:00〜13:50の50分が割り付けられ、不足は40分です。

<img src="assets/local-acceptance/emulator_planner_setup.png" width="360" alt="空きコマ計画の入力画面。開始10時35分、最低作業枠30分">
<img src="assets/local-acceptance/emulator_planner_50_40.png" width="360" alt="残り90分と最低30分で計算すると割付50分、不足40分。候補は13時から13時50分">

**予定の変更後に再計算**。カレンダーの「予定を追加」で、同じ日の13:00〜13:50に自分のみの固定予定を保存しました。空きコマ計画を開き直して同じ入力を指定すると、候補は1件から0件になり、割付0分・不足90分になりました。

<img src="assets/local-acceptance/emulator_planner_fixed_event.png" width="360" alt="予定の作成画面で架空予定の開始を13時、終了を13時50分に指定">
<img src="assets/local-acceptance/emulator_planner_0_90.png" width="360" alt="固定予定を保存した後、同じ残り90分と最低30分で候補は0件、割付0分、不足90分">

追加した予定を取り消し、11:00からの固定予定を12:40までに変更すると、12:40〜13:50の候補1件、割付70分・不足20分になりました。

<img src="assets/local-acceptance/emulator_planner_70_20.png" width="360" alt="固定予定を変更した後の空きコマ計画。12時40分から13時50分の70分を割り付け、不足は20分">

### Android API 36エミュレーター2台とローカルSupabase

試験用stagingをローカルSupabaseに接続し、初期締切17:00の架空課題を両端末で読み込みます。オフラインでAは18:00、Bは19:00に変更します。一方の同期を確認してからもう一方を接続し、設定の「Schedule sync」で競合を確認します。競合側で「サーバー版を使用」を選ぶと、Aを先に復帰させた試験では18:00、Bを先に復帰させた試験では19:00になります。

接続用Debug APK `443fff792481fe2ebeb8ad8cc4c5507e0aa84b0baea8d1cd8a90994ff893c7bb` を両端末で使用しました。各回で後から接続した端末に同じ課題の未同期編集が残り、アプリ再起動後も競合を表示しました。サーバー版の採用後、Aが先の課題は18:00、Bが先の課題は19:00で両端末とサーバーが一致しました。どちらもrevision 2で、作成と更新が1件ずつでした。

参考画像は同じ操作を行った先行の接続用APK `dd86a35589433d6c7487f7da17216ed331af23fb0d75ea8b67608999f64c9754` のエミュレーターです。

<img src="assets/local-acceptance/emulator_sync_converged.png" width="360" alt="修正後のAndroidエミュレーター。A先の架空課題の締切は18時、B先は19時">

### Windows PCのFlutter画面テストとローカルSupabase

閲覧者で認証したローカルSupabaseの応答を、同じ候補版のフレンド時間割画面に表示しました。架空入力は5月1日10:00〜11:00、タイトル「架空のゼミ予定」、教室「合成教室 B205」、詳細「架空の実習準備」です。

| 設定 | 閲覧者側の実測 |
|---|---|
| 非公開 | 予定0件。 [画面](assets/local-acceptance/pc_sharing_private.png) |
| 予定ありのみ | 10:00〜11:00に「予定あり」。 [画面](assets/local-acceptance/pc_sharing_busy_only.png) |
| タイトルのみ | 時間帯と「架空のゼミ予定」。 [画面](assets/local-acceptance/pc_sharing_title_only.png) |
| 詳細まで | 時間帯とタイトル、教室と詳細。 [画面](assets/local-acceptance/pc_sharing_full.png) |

<img src="assets/local-acceptance/pc_sharing_private.png" width="360" alt="非公開。共有されている予定はありませんと表示">
<img src="assets/local-acceptance/pc_sharing_busy_only.png" width="360" alt="予定ありのみ。10時から11時に予定ありと表示">
<img src="assets/local-acceptance/pc_sharing_title_only.png" width="360" alt="タイトルのみ。10時から11時の架空のゼミ予定と表示">
<img src="assets/local-acceptance/pc_sharing_full.png" width="360" alt="詳細まで。架空のゼミ予定の下に合成教室B205と架空の実習準備を表示">

### Androidエミュレーターでの共有と共通空きコマ

接続用APK `443fff792481fe2ebeb8ad8cc4c5507e0aa84b0baea8d1cd8a90994ff893c7bb` とローカルSupabaseを使用しました。所有者が11月29日09:30〜10:15の架空予定の公開範囲を更新し、別アカウントで「共有」「友だち」から同じ友だちの時間割を開きました。詳細まで共有した後に非公開へ戻して開き直すと、表示は0件に戻りました。

<img src="assets/local-acceptance/emulator_share_private.png" width="360" alt="Androidの閲覧者側。非公開のため共有予定は0件">

<img src="assets/local-acceptance/emulator_share_busy_only.png" width="360" alt="Androidの閲覧者側。09時30分から10時15分の枠と予定ありだけが表示される">

<img src="assets/local-acceptance/emulator_share_title_only.png" width="360" alt="Androidの閲覧者側。時間帯と架空の共同演習の名前が表示され、場所とメモは表示されない">

<img src="assets/local-acceptance/emulator_share_full.png" width="360" alt="Androidの閲覧者側。架空の共同演習の時間帯、合成教室B205、架空の準備メモが表示される">

同じ接続版で「共有」の「空きコマ」から、友だちを参加者に選んで11月29日の09:00〜11:00、最小30分で検索しました。09:30〜10:15を除いた09:00〜09:30と10:15〜11:00が候補に出ました。

<img src="assets/local-acceptance/emulator_friend_availability.png" width="360" alt="Androidの共通空きコマ検索。候補は09時00分から09時30分と10時15分から11時00分">

### 直前版のソースでの接続追試

実装 `d05e96f895d327429afe54377398bbc81a6c74db` で、WindowsのFlutter画面テストと専用ローカルSupabaseを使用しました。各公開設定で架空の所有者と閲覧者を用意し、所有者の公開範囲画面で保存したあと、別セッションの友だちの時間割で `get_friend_schedule` のHTTP 200応答と画面表示を照合しました。

| 所有者の設定 | 別アカウントの取得・表示 | Flutterテスト |
| --- | --- | --- |
| 自分のみ | 共有する予定0件 | [PRIVATE](../apps/mobile/test/p163_friend_visibility_private_live_test.dart) |
| 予定ありのみ | 「予定あり」1件、元のタイトル・教室・メモは表示なし | [BUSY_ONLY](../apps/mobile/test/p152_friend_visibility_busy_only_live_test.dart) |
| タイトルのみ | タイトル1件、教室・メモは表示なし | [TITLE_ONLY](../apps/mobile/test/p162_friend_visibility_title_only_live_test.dart) |
| 詳細まで | タイトル・教室・メモを含む1件 | [FULL](../apps/mobile/test/p148_friend_visibility_live_save_to_other_viewer_test.dart) |

追試では試験側の接続先と入力方法のみを専用スタックに合わせました。架空予定は継承で、所有者のカレンダーの公開上限を「詳細まで」に設定します。カレンダーの上限が「自分のみ」の対照では、友だち別を「予定ありのみ」にしても、閲覧側の応答は0件でした。

同じソースで、[二つのSQLiteクライアントの再同期](../apps/mobile/tool_tests/schedule_sync_local_supabase_test.dart)と[実Authを使った課題ライフサイクル](../apps/mobile/tool_tests/phase6_auth_sync_local_supabase_test.dart)の既存テストも実行し、2件とも合格しました。オフライン相当のキューからの反映、再起動・再送での重複防止、競合時にサーバー上の確定版が保たれることを照合します。アプリ上のAndroid接続経路、各公開範囲を同じA/Bで順に切り替えた画面、2台の競合は上記の旧接続用APKの実測です。

### 見出し修正版の同じA/Bでの切り替え

実装 `2880a3991b018954bb32f419311f77149c23a99c` をWindowsのFlutter画面テストと専用ローカルSupabaseで実行しました。架空の同じ所有者A・閲覧者B・予定1件を全工程で使いました。予定の公開範囲は継承とし、カレンダーの公開上限は「詳細まで」に設定しました。

1. Aが公開範囲で「予定ありのみ」を選んで保存。Bが別の認証セッションで「共有」→「友だち」の時間割を開くと、「予定あり」1件を表示しました。予定の元タイトル・教室・メモはHTTP 200応答にも含まれませんでした。
2. 同じAが「タイトルのみ」に変更して保存。同じBで再ログインし、同じ時間割を開くと、架空の「架空の演習課題 1」を1件表示しました。教室「合成教室 B205」とメモ「架空の実習準備」は引き続き応答にも表示にも含まれませんでした。
3. Aが「詳細まで」に変更して保存。同じBが時間割を開くと、HTTP 200応答と画面の両方に、架空のタイトル・教室・メモがそろいました。
4. Aが「非公開」に変更して保存。同じBが時間割を開くと、HTTP 200応答の予定は0件になり、「共有されている予定はありません」と表示しました。架空のタイトル・教室・メモも応答と画面から消えました。

再現には、ローカルSupabaseに架空の2アカウントを作り、友だちとして承認済みにします。Aの継承予定を日本時間2026年11月29日09:30〜10:15に1件用意し、AとBそれぞれの対象学期にこの日を含めます。Aの初期公開範囲を「非公開」、Aのカレンダーの上限を「詳細まで」にします。対象データは同じまま、テストごとにログインし直します。

[BUSY_ONLY](../apps/mobile/test/p152_friend_visibility_busy_only_live_test.dart) → [TITLE_ONLY](../apps/mobile/test/p162_friend_visibility_title_only_live_test.dart) → [FULL](../apps/mobile/test/p148_friend_visibility_live_save_to_other_viewer_test.dart) → [PRIVATE](../apps/mobile/test/p163_friend_visibility_private_live_test.dart) の順で、`apps/mobile` から `flutter test --no-pub <テストのパス>` を1本ずつ実行します。接続先と各テストの試験データ入力は、[接続試験の一覧](../scripts/flutter_connected_tests.json)とテスト内のfixture定義を参照してローカル環境に合わせます。4本とも公開範囲の保存と閲覧はアプリの画面と実認証を通り、HTTP応答とFlutter画面の両方を確認しました。[別アカウントのAndroid閲覧画面での4段階共有](LOCAL_ANDROID_FIXED_SHARING.md)も記録しました。以下のAndroid再接続試験は同じ架空アカウントの2端末です。

同じ修正版のソースで、前節の再同期・実Authの2テストも合格しました。SQLiteにたまった変更の再接続後の反映、再起動・再送後の重複防止と、競合時の確定版の保持を確認しました。

### 見出し修正版のAndroid 2台での再接続と競合

同じ実装 `2880a3991b018954bb32f419311f77149c23a99c` から、ローカル接続試験用のstaging Debug APKを作成しました。SHA-256は `2870edee90993dc4afb6503d50339da8464f6abd393edc051b4e0fd84db244b1` です。Android 16／API 36のエミュレーターA・Bに同じAPKを導入し、各端末のインストール後のSHAを照合しました。配布版の実機測定は[別の固定APKの記録](LOCAL_DEMO_FIXED_REGRESSION.md#実物pixel-7aでの件数と切り替え)を参照してください。

1. 同じ架空アカウントで両端末に入り、Aの課題一覧から試験用課題を17:00締切で作ります。Bを接続して画面の17:00、サーバーのrevision 1と作成1件を確認します。
2. 各端末を機内モードにして同じ課題をAで18:00、Bで19:00に編集します。冷起動後も両端末に各自の変更が残り、サーバーの17:00とrevision 1を保持しました。
3. Aから復帰し、同期の再試行後にサーバーを18:00、revision 2、作成1件・更新1件と照合しました。Bを後から復帰すると競合1件となり、冷起動後もBの19:00と競合表示が残りました。Bで「サーバー版を使用」を選ぶと18:00に戻り、サーバーのrevisionと件数は同じでした。

別の架空課題を同じ17:00から開始し、Bから先に復帰する順番も確認しました。Aの18:00とBの19:00は切断中の冷起動後にも残りました。Bが先に19:00を反映した後、Aの競合は冷起動後も1件でした。Aが通常画面で「サーバー版を使用」を選ぶと、Aのリストも19:00に一致しました。

| 復帰順 | A・B・サーバーの確定締切 | サーバーの変更履歴 |
| --- | --- | --- |
| A → B | 18:00 | revision 2、作成1件・更新1件 |
| B → A | 19:00 | revision 2、作成1件・更新1件 |

試験用AVDのゲストOSで起動待ちや応答停止が発生し、通常ホームと固定APKのSHAを確認してから再開しました。両端末で試験前の設定を復元して停止しました。Windowsでの2アカウントの共有試験は前節に記載しています。


## コードの確認順とコマンド

1. [作業枠の計算](../packages/shared_domain/lib/src/personal_study_plan.dart)と[課題から開く計画画面](../apps/mobile/lib/features/assignment/presentation/personal_study_plan_sheet.dart)で、固定予定の除外と確定時の登録を確認します。
2. [Androidの朝アラーム契約](../apps/mobile/android/app/src/main/kotlin/jp/universityschedule/alarm/MorningAlarmContract.kt)と[Dartのリンク処理](../apps/mobile/lib/app/deep_link_controller.dart)で、同じTodayの宛先が使われることを確認します。
3. [ローカルSupabase再同期の実行スクリプト](../scripts/run_mobile_schedule_sync_local_supabase.sh)と[検証範囲](TESTING.md)で、ローカルの移行・同期の試験条件を確認します。
4. [認証セッションの状態](../apps/mobile/lib/features/auth/application/auth_providers.dart)と[同期の実行条件](../apps/mobile/lib/features/timetable/application/schedule_sync_runtime.dart)で、切断中の保存と通信復帰後の再送を確認します。

リポジトリのルートから、今回の画面と遷移を絞って実行できます。

```powershell
Set-Location apps/mobile
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter analyze --fatal-infos --fatal-warnings
flutter test test/personal_study_plan_sheet_test.dart test/academic_journey_v11_test.dart test/today_offline_restart_test.dart test/document_import_chat_screen_test.dart test/deep_link_test.dart test/router_guard_test.dart
flutter test test/storage_preparation_test.dart test/sqlite_storage_guard_test.dart test/offline_auth_continuity_test.dart
Set-Location android
./gradlew.bat :app:testStagingDebugUnitTest --no-daemon
```

作業枠の計算を単体で確認する場合は、リポジトリのルートから実行します。

```powershell
Set-Location packages/shared_domain
dart pub get
dart test test/personal_study_plan_test.dart
```

自分の検証用Supabaseを起動した状態で、共有の認可と表示範囲をSQLから確認します。リポジトリのルートから実行します。

```powershell
supabase test db --local supabase/tests/p84_share01_friend_projection_acl.sql supabase/tests/p84_friend_explicit_event_full_over_default_busy.sql supabase/tests/p84_group_default_visibility_matrix.sql
```

PCで競合と再起動を追試する場合は、リポジトリのルートから `bash scripts/run_mobile_schedule_sync_local_supabase.sh` を実行します。これはローカルSupabaseに対する試験です。架空課題の初期締切は17:00です。サーバーに送る前に、Aの端末に18:00、Bの端末に19:00を保存します。先にAを同期すると18:00、先にBを同期すると19:00に揃います。競合側の編集はデータベースを開き直してからも保持され、サーバー版を採用して再度開き直すと採用後の締切を表示します。同じ編集を再送した後もrevisionは2、追加変更は0件です。
