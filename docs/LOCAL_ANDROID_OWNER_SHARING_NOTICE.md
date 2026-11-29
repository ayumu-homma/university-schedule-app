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

## Windows Flutterでの接続回帰

上記と同じ実装から、専用ローカルSupabaseにつないだWindows Flutterでも公開範囲を保存しました。架空のAの設定画面から、同じ予定1件に対し別アカウントBへの公開範囲を順番に変更し、Bの実認証セッションで取得した応答と画面を照合しました。

| Aの保存値 | Bの応答と画面 | テスト |
| --- | --- | --- |
| 予定ありのみ | 時刻と「予定あり」。タイトル、教室、メモは表示されない | [BUSY_ONLY](../apps/mobile/test/p152_friend_visibility_busy_only_live_test.dart) |
| タイトルのみ | 時刻とタイトル。教室とメモは表示されない | [TITLE_ONLY](../apps/mobile/test/p162_friend_visibility_title_only_live_test.dart) |
| 詳細まで | 時刻、タイトル、教室、メモを表示 | [FULL](../apps/mobile/test/p148_friend_visibility_live_save_to_other_viewer_test.dart) |
| 自分のみ | 応答も表示も0件 | [PRIVATE](../apps/mobile/test/p163_friend_visibility_private_live_test.dart) |

接続試験は `apps/mobile` から `flutter test --no-pub <テストのパス>` を1本ずつ実行します。必要な試験入力は[接続試験リスト](../scripts/flutter_connected_tests.json)と各テストの定義を参照し、ループバックの接続先を自分の使い捨て環境に合わせます。今回の実行は同じ架空のA/Bと予定を使えるよう試験用の接続先と入力の読み込みだけを調整しました。

同じクリーン取得のWindows Flutterで `python ../../scripts/run_flutter_local_tests.py` を実行し、146ファイルのローカル試験で879件成功、失敗0、スキップ3でした。上表の接続試験は別に実行し、4件すべて成功しました。

閲覧者側の共有4段階は、別の固定接続版で観測しました。[閲覧者側の手順・画像](https://github.com/ayumu-homma/university-schedule-app/blob/45cd0e869749c5ab41ca7a51b112bfdb5fae7366/docs/LOCAL_ANDROID_FIXED_SHARING.md)

### 課題一覧の修正候補で共有4段階を再確認

署名候補 `a8c5b02c…` と同じソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b` のWindows Flutterで、上表の4本を再実行しました。ローカルSupabaseに架空のA/Bと検索範囲内の未来の予定1件を用意します。Aの共有設定で表の上から順に保存し、その都度Bが別認証で読み直します。各段階でHTTP応答とBの閲覧画面が上表どおりで、最後に「自分のみ」に戻すと0件です。4本すべて成功しました。

対象は候補と同じソースのWindows接続試験です。上にリンクしたAndroidの画像は先行の接続版の記録です。

### 締切表示を修正した候補ソースで共有と再同期を追試

ソース `e62c19c269cbd6d8f7c5d06df568425cf4489f65` のWindows Flutterを、専用ローカルSupabaseにつないで試しました。架空の所有者Aと閲覧者Bは別アカウントです。Aの共有設定を上表の順で保存し、Bが各段階でログインし直しました。Aが保存した範囲、BのHTTP応答と閲覧画面は4段階とも一致しました。「予定ありのみ」では科目名・場所・メモが出ず、「タイトルのみ」では名前だけ、「詳細まで」では場所とメモも表示され、「自分のみ」へ戻すと0件です。再現に使う4本の接続試験と入力の作り方は上表にあります。

再同期は架空の1アカウントの独立した2セッションで3件です。

- 競合なしでは、オフラインで締切を17:00から19:00に編集し、SQLiteを開き直して未送信1件を確認しました。再接続で更新1回、両セッションが19:00・revision 2になり、もう一度同期しても送信は増えませんでした。
- A先着では18:00、B先着では19:00がサーバー版です。後着側の設定画面で「キャンセル」すると端末時刻と未送信メモが残り、「サーバー版を使用」すると先着側の締切・メモに揃いました。履歴はそれぞれ作成1件・更新1件です。

Windows Flutterの試験から製品の同期処理を呼び、競合時は製品の設定画面を操作しました。同じソースの署名APK `03dcdbd9…` はローカルデモです。[そのAPKのエミュレーター操作](LOCAL_DEMO_FIXED_REGRESSION.md#androidエミュレーターで追加の取消と再起動を確かめる)では締切と作業予定を確認しました。

## 最新のカレンダー候補で引き継ぐ接続試験

| 確認項目 | 実際に試した版と環境 | 候補ソース `e775987` との照合 |
| --- | --- | --- |
| 友だちへの共有4段階 | 上表の Windows Flutter `c2990d8`、別認証のA/B | 友だちの共有設定・閲覧・取得処理、4本の接続試験、Supabaseの共有判定は同一。予定編集では、選んだ公開範囲に応じて保存前の説明が変わるようになりました。 |
| 締切競合の再同期 | [Androidの通常ランチャーと専用バックエンド](#次版のandroid通常起動から同じ競合を確認する)、接続APK `8796e694` | 同期キュー、課題、設定画面、Supabaseの同期処理は同一。 |
| 共有した予定の追加・取消と共通空き時間 | Windows Flutter `dec07f32`、別認証のA/Bで[通常画面の往復](#予定を取り消して共通の空きコマを戻す) | アプリ実行ソースの変更はカレンダーの表示切替ラベルだけ。予定編集、取得、同期、空き時間の計算は同一。 |

差分はリポジトリのルートで `git diff --name-only c2990d8 e775987 -- apps/mobile/lib supabase packages` と `git diff --name-only dec07f32 e775987 -- apps/mobile/lib supabase packages` で確認できます。上表は先行版の実測と候補ソースの差分照合です。[候補APK `f323d74c` の検証範囲](LOCAL_DEMO_FIXED_REGRESSION.md#カレンダーの表示切替を狭い画面で読む)をあわせて参照してください。


## 締切が競合したときの確認

次の接続試験は、上記の表示変更を含むソース `c2990d8d41c0832e108cd04a7ec35722e9399be2` を、Windows Flutterの実際の設定画面と専用ローカルSupabaseで確認したものです。架空の1アカウントで独立した2つの認証セッションを開き、それぞれ別のSQLiteを使いました。

1. 架空課題を締切17:00で作成し、AとBにサーバーのrevision 1が読み込まれたことを確認します。
2. 送信前にAで18:00、Bで19:00に編集します。片方を先に同期させてrevision 2にし、後からもう片方のrevision 1の更新を送ります。後着にはHTTP 200の応答で `conflict` が返ります。
3. 後着側の設定から「Schedule sync」→「サーバー版」を開きます。課題名、端末の締切、サーバーの締切を見て「キャンセル」を押します。競合のキュー項目、端末側の時刻と未送信メモが保持されます。
4. 再度開いて「サーバー版を使用」を押します。先に同期した時刻とメモが端末に反映され、処理待ちの競合がなくなります。サーバー側の履歴は作成1件と更新1件です。

| 実行順 | 後着側に表示された締切 | 取消後 | 採用後 |
| --- | --- | --- | --- |
| Aを先に同期、明テーマ | 端末19:00／サーバー18:00 | 端末19:00と未送信メモ | 端末・サーバーとも18:00 |
| Bを先に同期、暗テーマ | 端末18:00／サーバー19:00 | 端末18:00と未送信メモ | 端末・サーバーとも19:00 |

暗テーマの測定では幅390 dp、文字130%で日時が両方表示されることも確認しました。ここで使ったWindows Flutter試験では、テスト用の認証済みプロフィールを設定画面に渡し、本物の同期キュー、RPC応答、競合確認と採用処理を使っています。次版APKのAndroid通常起動での追試は次の節に掲載しています。

### 課題一覧の修正候補で再接続と競合を追試

署名候補 `a8c5b02c…` と同じソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b` のWindows Flutterで、専用ローカルSupabaseと、同じ架空アカウントにログインした独立の2セッションを使いました。

- 競合なし。締切17:00の課題を同期し、Bだけ通信を遮断して19:00に編集します。BのSQLiteを閉じて開き直すと、同じ未送信編集が1件残り、サーバーはrevision 1です。通信を戻して同期すると更新1回で両側が19:00・revision 2になり、再度同期しても追加送信は0件でした。
- 競合あり。上の手順を先着順を変えて2回実施します。Aを先に同期すると18:00、Bを先に同期すると19:00がサーバー版になります。後着側の設定画面で「キャンセル」すると未送信の時刻とメモが残り、「サーバー版を使用」で先着側の値に揃いました。サーバーの変更履歴は各回とも作成と更新の2件です。

Windowsの試験で通信経路を遮断・復帰し、製品の同期処理を呼びました。競合側では上記の設定画面を操作しています。Androidの通常起動での操作は次節の接続版の記録です。

### 次版のAndroid通常起動から同じ競合を確認する

ソース `c2990d8d41c0832e108cd04a7ec35722e9399be2`、接続用Debug APKのSHA-256 `8796e694f05e74487efa41d44dfaeebb3faa70a8333675d689525a20fa69b3e2`。Android 16 API 36の専用エミュレーター1台を通常ランチャーから起動し、架空アカウントを専用ローカルSupabaseに接続しました。

1. 締切17:00・メモなしの架空課題を端末へ読み込みます。機内モードにして課題の編集画面から締切とメモを保存します。この時点で端末とサーバーの値が異なることを確認します。
2. 端末がオフラインの間に、専用サーバーの同じ同期RPCで、元のrevision 1に対する先着更新を行います。端末をオンラインに戻し、設定の「Schedule sync」から「サーバー版」を開きます。課題名と両方の締切が表示されます。
3. 「キャンセル」で端末の締切・未送信メモが残り、再度開いても同じ競合を確認できます。「サーバー版を使用」でサーバーの締切・メモに揃い、同期警告が消えます。終了・通常起動後も採用した内容を表示します。

| Androidのテーマ | 競合確認 | 取消後 | 採用後と冷起動後 |
| --- | --- | --- | --- |
| 明 | 端末19:00／サーバー18:00 | 19:00と端末メモ | 18:00とサーバーメモ |
| 暗 | 端末18:00／サーバー19:00 | 18:00と端末メモ | 19:00とサーバーメモ |

各回のサーバー記録は新規適用1、先着更新の適用1、後着更新の競合1です。最終revisionは2で、変更履歴は作成・更新の2件です。端末は1台で、先着更新は架空の所有者に限定した専用サーバーのRPCで行いました。日付・時刻はアプリ上の日本時間です。

<img src="assets/local-acceptance/android-next-conflict-light-compare.png" width="420" alt="Androidエミュレーターの明テーマ。課題名と端末19時、サーバー18時を並べ、取消と採用を選べる">
<img src="assets/local-acceptance/android-next-conflict-dark-compare.png" width="420" alt="Androidエミュレーターの暗テーマ。課題名と端末18時、サーバー19時を並べ、取消と採用を選べる">

明テーマの取消後と採用後の冷起動です。あとで見返すときも、締切とメモの両方で値を比較できます。実画面の警告本文と「確認」の文字／背景のコントラストは、明7.65:1、暗7.86:1でした。

<img src="assets/local-acceptance/android-next-conflict-cancelled.png" width="420" alt="Androidエミュレーターで取消後の課題詳細。同期警告と端末の19時・未送信メモが表示される">
<img src="assets/local-acceptance/android-next-conflict-cold-adopted.png" width="420" alt="Androidエミュレーターでサーバー版を採用して通常起動した課題詳細。18時とサーバー側のメモを表示する">

## グループの共通空き時間を予定追加後に検索する

ソース `c2990d8d41c0832e108cd04a7ec35722e9399be2` のWindows Flutterで、「グループ詳細」→「メンバーの共通空き時間を検索」を使いました。専用ローカルSupabase上の架空の主催者と参加者を同じグループに入れ、別々の認証セッションを使いました。対象日は同じ日本時間の日付です。

1. 主催者に09:40〜10:00、参加者に09:30〜10:15の個人予定を用意します。参加者の共有範囲は「予定ありのみ」です。
2. 主催者のグループ詳細で2人を選び、開始09:00、終了11:00、最低30分で検索します。候補は09:00〜09:30と10:15〜11:00です。
3. 参加者のセッションで個人予定10:15〜11:00を追加します。この試験では参加者の認証済みの同期RPCを呼び、通常の予定作成フォームを使う検証は行っていません。
4. 主催者が同じ条件で再検索すると、09:00〜09:30だけが残ります。再検索のIDは変わり、メンバー構成の識別値は同じでした。参加者側の予定名と場所を候補APIが返していないことも確認しました。

検索と結果の有効性確認はそれぞれ2回成功し、実APIと通常のグループ画面が一致しました。既存の[接続試験](../apps/mobile/test/p145_group_availability_live_auth_stream_test.dart)を、専用ローカル環境の架空入力と予定追加後の再検索に合わせたWindows Flutterの試験です。


### 参加者の予定入力から検索し直す

次版ソース `c2990d8d41c0832e108cd04a7ec35722e9399be2` のWindows Flutterで、架空のAとBを別の実認証セッションで使いました。専用ローカルSupabaseとBのSQLiteを使用しています。Bのフォームには試験入口で対象日時を渡し、公開範囲・予定名・メモを入力して保存しました。

1. Aのグループ画面で、同日09:00〜11:00を最低30分で検索します。Aに09:40〜10:00、Bに09:30〜10:15の予定があるため、09:00〜09:30と10:15〜11:00の2件です。
2. Bが「予定を作成」で10:15〜11:00を「自分のみ」として保存します。Aが同じ条件で検索すると2件が残ります。「自分のみ」の予定は相手の共通空き時間の計算に含まれません。

<img src="assets/local-acceptance/windows-group-b-private-form.png" width="520" alt="Windows FlutterのBの予定作成画面。架空のタイトルとメモ、10時15分から11時、自分のみの選択と保存ボタン">

<img src="assets/local-acceptance/windows-group-a-private-search.png" width="420" alt="Windows FlutterのAの検索結果。Bの自分のみの予定の保存後も9時から9時30分と10時15分から11時の2候補が残る">

3. Bが同じ予定を開き、「予定ありのみ」に変更して保存します。Aが再検索すると09:00〜09:30だけが残ります。どちらの公開範囲でも、Aの画面と検索・一覧APIの応答にBの予定名やメモは含まれません。

<img src="assets/local-acceptance/windows-group-a-busy-search.png" width="420" alt="Windows FlutterのAの検索結果。Bが予定ありのみに変更すると、9時から9時30分の1候補だけが残る">

実測ではBの本番フォームの保存でSQLiteの同期キューに入り、通常の同期コントローラーが新規と更新を1件ずつ処理しました。サーバーはいずれも適用済みを返し、Bの予定IDは同じでした。Aのグループ画面からの検索と結果の検証は各3回成功しました。

### 保存前に、選んだ公開範囲の説明を確認する

Windows上のFlutterで、ソース `0ab57e6406b20510788cbe1d34ef2cbd15563bcb` の予定作成・編集画面とグループ検索画面を操作しました。フォームでは、相手に表示される内容と、相手の共通空き時間の候補への反映を選択ごとに説明します。課題の提出状況に関する説明も確認できます。

1. 上の手順と同じグループを、専用ローカル接続の架空アカウントA・Bで用意します。Aに09:40〜10:00、Bに「予定ありのみ」の09:30〜10:15を登録します。対象日は同じ日本時間の日付にそろえます。
2. Bがカレンダーの「予定を作成」で10:15〜11:00の個人予定を開きます。架空の予定名とメモを入れ、公開範囲を切り替えて説明が変わることを確認します。「自分のみ」に戻すと非公開の説明に戻ります。そのまま保存します。

<img src="assets/local-acceptance/windows-visibility-b-private-form.png" width="380" alt="Windows Flutterの予定作成。自分のみを選ぶと、相手には表示されず、相手の共通空き時間の計算にも含まれないと説明する">

3. グループ詳細からAが2人を選び、09:00〜11:00・最低30分で検索すると、09:00〜09:30と10:15〜11:00の2件が残ります。同じ条件でB自身が検索すると、09:00〜09:30だけが残りました。

<img src="assets/local-acceptance/windows-visibility-a-private-search.png" width="380" alt="Windows FlutterのAの共通空き時間。Bの自分のみの予定を保存した後も9時から9時30分と10時15分から11時の2件が残る">

4. Bが同じ予定を編集し、「予定ありのみ」の説明に切り替わることを確認します。一度保存せずに閉じて開き直すと「自分のみ」とその説明に戻ります。改めて「予定ありのみ」を選び、保存します。

<img src="assets/local-acceptance/windows-visibility-b-busy-form.png" width="380" alt="Windows Flutterの予定編集。予定ありのみを選ぶと、相手に共有できるのは時間帯と予定ありの表示だけで、共有された時間帯が空き候補から外れると説明する">

5. Aが再検索すると、09:00〜09:30だけが残ります。Bの予定名とメモは「自分のみ」「予定ありのみ」の両方でAの画面と取得結果に表示されませんでした。

<img src="assets/local-acceptance/windows-visibility-a-busy-search.png" width="380" alt="Windows FlutterのAの共通空き時間。Bが予定ありのみに変更すると9時から9時30分の1件だけになる">

フォーム画像は350論理px幅・文字200%の実描画を切り出しています。[フォームの回帰試験](../apps/mobile/test/event_form_screen_test.dart)では、同じ幅と文字設定で作成・編集の両方について5種類の説明、選択を戻す操作、保存せず閉じて開き直す操作、スクロール後に「保存」を押せることを確認しました。Windowsで、`apps/mobile` から再現できます。

```powershell
flutter test --no-pub test/event_form_screen_test.dart
```

接続試験ではWindows上のFlutterテスト入口から本番フォームとグループ画面を開き、対象日時と参加者は試験入力で用意しました。Bのフォームが保存したSQLiteの同期キューから専用ローカルSupabaseへ、追加と更新を1件ずつ適用しました。A・Bは別々に認証しました。この節の対象環境はWindowsで、対象ビルドはFlutterのテスト実行です。

### Androidエミュレーターで保存前の説明と再編集を確認する

ソース `0ab57e6406b20510788cbe1d34ef2cbd15563bcb` から作った候補APKを、Windows上のAndroid 16（API 36、x86_64）エミュレーターの通常ランチャーで確認しました。候補のSHA-256は `f15b18a8fd40a13f4d3b6c1e797f8203cca7182ce57eade6cff77401cf788e42`、アプリの版表示は `1.1.0-staging`（versionCode 2）です。

1. `Uni Schedule (Staging)` を開き、「自分の時間割を作る」→「カレンダー」→「リスト」→「予定を追加」と進みます。「自分のみ」から公開範囲の5項目を順に選び、説明が切り替わることを確認します。保存せずにカレンダーへ戻って変更を破棄すると、作成画面を開き直した時点で「自分のみ」に戻ります。
2. 架空の予定名 `SampleVisibility` を入力します。「予定ありのみ」を選んで保存し、カレンダーのリストから同じ予定を開きます。「自分のみ」へ切り替えて変更を破棄し、予定を再編集すると「予定ありのみ」の説明に戻ります。

<img src="assets/local-acceptance/android-event-visibility-standard-busy-save.png" width="380" alt="Android 16エミュレーターの標準文字。予定ありのみの説明と保存ボタン">

3. 約350 dp幅・文字200％で通常ランチャーから起動し直します。手順2の予定を開くと保存済みの「予定ありのみ」が残っています。「自分のみ」への切替と破棄後の復元を繰り返し、説明を読んでスクロールすると「保存」まで進めます。

<img src="assets/local-acceptance/android-event-visibility-large-private-edit.png" width="380" alt="Android 16エミュレーターの文字200％。編集で自分のみを選ぶと非公開と相手の空き時間への反映を説明する">

<img src="assets/local-acceptance/android-event-visibility-large-restored-busy.png" width="380" alt="Android 16エミュレーターの文字200％。変更を破棄して予定を開き直すと保存済みの予定ありのみの説明へ戻る">

固定ソースをチェックアウトした作業ツリーの `apps/mobile` から、依存をロックファイルどおりに用意してビルドします。成果物は `build/app/outputs/flutter-apk/app-staging-profile.apk` です。署名にはローカルのテスト環境を使います。

```powershell
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter build apk --no-pub --flavor staging --profile --target-platform android-arm64,android-x64 --split-debug-info .dart_tool/visibility-symbols --dart-define=APP_ENV=local --dart-define=APP_DEMO_MODE=true --dart-define=APP_DEMO_FIRST_USE=true --dart-define=APP_DEEP_LINK_SCHEME=unischedule-staging
```

Androidの実測は、ローカルデモの予定作成・編集と保存状態です。共有相手の候補と非開示は上のWindows接続試験で検証しています。この候補の実物Pixelと、固定配布APKでの授業日の自然通知は別の検収です。

## Windows Flutterで授業コピーと繰り返し予定の1回だけの変更を追試

対象のアプリソースは `c2990d8d41c0832e108cd04a7ec35722e9399be2` です。Windows上のFlutterウィジェット試験で、本番の授業検索・授業詳細・繰り返し予定編集画面を開き、見本モードのDriftとメモリ内SQLiteに書き込んだ内容を読み戻しました。試験はアプリの画面ルートから始めます。Windowsの配布実行ファイル、Android、接続モードの大学間アクセス制御は今回の測定範囲外です。

1. 架空大学の「授業検索」に授業名 `Academic` と担当 `Suzuki` を入力して検索します。「Academic English」1件が表示されます。「コピー」を画面が切り替わる前に連続で2回押しても、個人時間割への追加は1件です。「授業詳細」を開き直しても同じ授業を表示し、SQLite上の火曜1限・B203とコピー元を確認できます。検索画面を開き直し、完了後に同じテンプレートを改めてコピーすると、個人時間割にさらに1件追加される挙動も確認しました。
2. 架空予定を6月29日から月曜09:00〜10:00の3回で用意します。編集の「例外を追加」で2026年7月6日を選び、「この回を変更」から開始を13:00、場所を「変更後の教室」にして保存します。終了は14:00になります。SQLiteから再計算した予定は、6月29日09:00〜10:00、7月6日13:00〜14:00、7月13日09:00〜10:00で、保存された例外は1件でした。日時は日本時間です。

[初回の準備と起動](LOCAL_ACCEPTANCE_WALKTHROUGH.md)に沿って依存と生成ファイルを用意し、`apps/mobile` から以下を実行します。焦点の[追試](../apps/mobile/test/course_copy_and_routine_occurrence_acceptance_test.dart)2件と既存回帰12件の計14件が成功しました。

```powershell
flutter test --no-pub test/course_copy_and_routine_occurrence_acceptance_test.dart test/course_search_screen_test.dart test/routine_flow_test.dart
```

通常ランチャーで操作した先行版の範囲は[Androidでの追試](LOCAL_ACCEPTANCE_WALKTHROUGH.md)に掲載しています。


### Windows Flutterの実画面で1回だけ変更する

ソース `c2990d8d41c0832e108cd04a7ec35722e9399be2` のカレンダーとルーティン編集を、Windows上のFlutterテストで描画・操作しました。架空の予定「画面変更例外」を使い、アプリ画面だけを切り出しています。

1. カレンダーのリストから毎週月曜の「画面変更例外」を開き、「例外を追加」で対象の回を2026年7月6日9:00にします。「この回を変更」を選び、変更後の開始を13:00、終了を14:00と確認し、「例外設定を保存」を押します。

<img src="assets/local-acceptance/windows-routine-only-one-edit.png" width="520" alt="Windows Flutterの例外設定。対象は7月6日9時。この回を変更を選び、開始13時・終了14時を指定した保存前の画面">

2. カレンダーの「リスト」に戻ります。「画面変更例外」は、6月29日と7月13日が9:00〜10:00のまま、7月6日だけが13:00〜14:00です。SQLiteの例外は1件でした。画面内の「サークル定例」も架空の見本です。

<img src="assets/local-acceptance/windows-routine-only-one-calendar.png" width="520" alt="Windows Flutterのカレンダー一覧。画面変更例外の6月29日と7月13日は9時から10時、7月6日だけが13時から14時">

### 課題一覧の修正候補で授業コピーと週予定の再表示を追試

署名候補 `a8c5b02c…` と同じソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b` のWindows Flutterで、SQLiteをファイルに保存して開き直す試験を2件行いました。

1. 同じ架空大学で `Academic` と教員 `Suzuki` を指定し、`Academic English` の「コピー」を続けて2回押します。増えた授業は火曜1限・B203の1件です。SQLiteを開き直して「時間割」の「日ごと」の火曜、「週全体」、授業詳細でB203と授業名を照合しました。
2. 上と同じ2026年6月29日・7月6日・7月13日の週予定を、09:00〜10:00・「元の教室」で用意します。7月6日の回だけ13:00〜14:00・「変更後の教室」に変えます。SQLiteを開き直してからカレンダーを「リスト」に切り替えると3件が再表示され、変更されたのは7月6日の1件だけです。前後の2件の時刻と場所は元どおりでした。

上の画像は先行Windows試験の例です。今回の結果はWindowsのウィジェット試験です。

### 実物Pixelで授業をコピーし、繰り返しの1回だけを変更する

Android 16の実物Google Pixel 6 Proで、候補APK `f15b18a8fd40a13f4d3b6c1e797f8203cca7182ce57eade6cff77401cf788e42`（ソース `0ab57e6406b20510788cbe1d34ef2cbd15563bcb`）を通常ランチャーから開き、ローカルデモで確認しました。候補の作成コマンドは上のAndroidエミュレーターの節にあります。

1. 「自分の時間割を作る」から「時間割」→「週全体」→火曜1限の空き枠を押します。「授業検索」で授業名 `Academic`、教員名 `Suzuki` を入力すると、架空大学の「Academic English」1件に絞られます。「コピー」を1回押し、授業詳細の火曜1限・B203・テンプレートからコピー済みを確認します。週の時間割も同じ授業が1枠です。

<img src="assets/local-acceptance/physical-pixel6pro-routine-course-search.png" width="380" alt="実物Pixel 6 Proの授業検索。AcademicとSuzuki、火曜1限で1件に絞り、コピーを選べる">

<img src="assets/local-acceptance/physical-pixel6pro-routine-course-copy.png" width="380" alt="実物Pixel 6 Proのコピー後の授業詳細。Academic English、火曜1限、B203、授業テンプレートからコピー済みを表示">

2. 「＋」→「ルーティンを追加」で `Sample Weekly Lab` を毎週日曜の10:00〜11:00、場所A101、終了条件「回数」3で保存します。実測の開始日は2026年11月29日です。別の日に追試する場合はこれから表示できる日曜にそろえ、中央の回を変更します。

<img src="assets/local-acceptance/physical-pixel6pro-routine-before-exception.png" width="380" alt="実物Pixel 6 Proの変更前の一覧。11月29日、12月6日、12月13日の3回はすべて10時から11時でA101">

3. カレンダーのリストで予定を開き、「例外を追加」→対象の回を12月6日10:00→「この回を変更」と進みます。開始13:00、終了14:00、場所B202を確認して「例外設定を保存」を押します。

<img src="assets/local-acceptance/physical-pixel6pro-routine-only-one-edit.png" width="380" alt="実物Pixel 6 Proの例外設定。12月6日10時の回だけ13時から14時、B202に変更する">

4. 保存直後に一覧を確認し、アプリのプロセスを完全終了して通常ランチャーから開き直します。11月29日と12月13日は10:00〜11:00・A101、12月6日だけ13:00〜14:00・B202でした。コピーした授業も再起動後の一覧に残りました。

<img src="assets/local-acceptance/physical-pixel6pro-routine-cold-restart.png" width="380" alt="実物Pixel 6 Proの完全再起動後。12月6日だけ13時から14時でB202、前後の回は10時から11時でA101。コピーした授業も残っている">

Pixel 6 Proの試験範囲はこの候補の授業検索・コピー、1回だけの変更、アプリ再起動後の表示です。固定配布APK `5c6c25b0…` の授業日の自然通知と接続用APKの同期検証には、それぞれの実測を使用します。

### グループ共有の4段階と空き時間のDB回帰

固定配布版のソース `2880a3991b018954bb32f419311f77149c23a99c` と次版 `c2990d8d41c0832e108cd04a7ec35722e9399be2` で、`supabase` のGitツリーが同じことを照合しました。2026年11月29日に専用ローカルDBで、架空グループを使った以下のpgTAP試験を実行しました。各試験のデータはトランザクションをロールバックして片付けました。

| 追試 | 観測 | 成功 |
| --- | --- | --- |
| [公開範囲の4段階](../supabase/tests/p84_group_default_visibility_matrix.sql) | 非公開は0件。「予定ありのみ」は時刻と「予定あり」。「タイトルのみ」は時刻とタイトルで、場所とメモは出ません。「詳細まで」は場所とメモも返します。 | 6件 |
| [グループ予定の一覧](../supabase/tests/p84_group_event_list_scope.sql) | メンバーは閲覧可能な予定のみ取得でき、非メンバーは一覧を取得できません。 | 7件 |
| [共通空き時間](../supabase/tests/group_availability.sql) | 対象予定、時刻の境界、非メンバーの拒否、参加者が外れた後の検索結果の無効化を確認しました。 | 36件 |

マイグレーション適用済みの使い捨てローカルSupabaseを起動し、リポジトリ直下からPowerShellで実行します。

```powershell
supabase test db supabase/tests/p84_group_default_visibility_matrix.sql
supabase test db supabase/tests/p84_group_event_list_scope.sql
supabase test db supabase/tests/group_availability.sql
```

今回の実測では既存の専用DB内の `psql` で同じ3ファイルを読み込み、pgTAPの計画数と49件すべての成功を照合しました。グループ画面から検索した結果は上の手順に掲載しています。


## 空きコマ計画で採用する前後の予定を確認する

次版ソース `c2990d8d41c0832e108cd04a7ec35722e9399be2` のWindows Flutterで、同じカレンダーを使い続けた状態で確認しました。空きコマ計画を開いた時点では残作業時間が「未設定」です。90分、最低30分を入れると50分を割り付け、40分不足します。別の予定の追加で0分／90分、元の固定予定の短縮後は70分／20分でした。

「予定に追加」で確認を開いても、SQLite内の予定ID・件名・開始と終了は変わりません。「戻る」で取り消しても全件が同じです。確認を開き直して「追加する」を押すと、候補の12:40〜13:50が非公開の作業予定1件として加わり、元からある予定のID・件名・開始と終了は保持されます。

[試験ファイル](../apps/mobile/test/personal_study_plan_sheet_test.dart)にはカレンダー操作による再計算とSQLiteでの採用前後の照合を含めています。`apps/mobile` で `flutter test --no-pub test/personal_study_plan_sheet_test.dart` を実行します。Windows上のウィジェット試験2件が成功しました。

### Androidエミュレーターで作業予定を取り消してから追加する

ソース `0ab57e6406b20510788cbe1d34ef2cbd15563bcb` の候補APK `f15b18a8fd40a13f4d3b6c1e797f8203cca7182ce57eade6cff77401cf788e42` をAndroid 16（API 36、x86_64）エミュレーターの通常ランチャーから起動して確認しました。

1. 「自分の時間割を作る」から、架空課題 `Plan Sample` の締切を13:50にします。同じ日の11:00〜13:00に架空の個人予定 `Plan Fixed Event` を登録します。カレンダーのリストは、個人予定と課題の2件です。実測日は2026年11月29日で、時刻は日本時間です。
2. 課題の「詳細」→「空きコマ計画」で同じ日、開始10:35、残作業90分を指定します。最低25分で空きが10:35〜11:00の25分と13:00〜13:50の50分だと確認できます。最低30分に戻すと、割付50分・不足40分です。計画の終了欄は22:00ですが、候補は課題の締切13:50までです。

<img src="assets/local-acceptance/android-f15-planner-two-open-windows.png" width="380" alt="Androidエミュレーター。残作業90分、最低25分で、10時35分から25分と13時から50分の空きが表示される">

<img src="assets/local-acceptance/android-f15-planner-allocation.png" width="380" alt="Androidエミュレーター。最低30分に戻すと、13時から50分の割付と40分の不足が表示される">

3. 「予定に追加」を押すと、13:00〜13:50を非公開で登録する確認が出ます。「戻る」を押してカレンダーを確認すると、元の個人予定と課題の2件のままです。

<img src="assets/local-acceptance/android-f15-planner-confirm-unchanged.png" width="380" alt="Androidエミュレーター。13時から13時50分を非公開で登録する確認に、戻ると追加するが表示される">

<img src="assets/local-acceptance/android-f15-planner-after-cancel.png" width="380" alt="Androidエミュレーター。戻るで取り消した後の一覧は2件で、作業予定は表示されない">

4. 同じ候補で確認を開き直して「追加する」を1回押します。「作業：Plan Sample」が13:00〜13:50の1件だけ増えます。アプリのプロセスを完全終了し、通常ランチャーから開き直した後も3件で、元の個人予定11:00〜13:00と課題の表示13:50〜14:05は同じでした。

<img src="assets/local-acceptance/android-f15-planner-after-cold.png" width="380" alt="Androidエミュレーターの再起動後。元の個人予定と課題の間に13時から13時50分の作業予定が1件表示される">

## Androidの週ウィジェットから変更後の教室を確認する

ソース `0ab57e6406b20510788cbe1d34ef2cbd15563bcb` の候補APK `f15b18a8fd40a13f4d3b6c1e797f8203cca7182ce57eade6cff77401cf788e42` をAndroid 16（API 36、x86_64）エミュレーターで使いました。初期仕様の[ウィジェットの表示項目](university_schedule_app_spec_v0.4.md#134-表示項目)では、セル内の教室は任意です。

1. 通常ランチャーから「見本を試す」を選びます。アプリの「設定」→「ウィジェット」→「教室」→「Androidウィジェットを更新」と進みます。Androidホームを長押しし、Widgetsから `Uni Schedule (Staging)` の4×4「月曜から金曜までの時間割」を追加します。
2. 月曜2限のセルから授業詳細を開くと、「アルゴリズムとデータ構造Ⅰ」の教室はA101です。「授業を編集」で教室をC207に変更し、「保存」を押してAndroidホームに戻ります。

<img src="assets/local-acceptance/android-f15-widget-baseline-detail.png" width="380" alt="Androidエミュレーター。変更前にウィジェットから開いた月曜2限の授業詳細で教室A101を表示">

3. 保存タップの4.6秒後にホームへ戻り、最初に読み取れた8.3秒後のセルの読み上げラベルはC207でした。教室変更後に手動更新は押していません。4×4のセルでは長い授業名が省略され、教室は見えません。ウィジェット部分の画素は変更前・変更後・再起動後で一致しました。C207を確認するには月曜2限の枠をタップします。

<img src="assets/local-acceptance/android-f15-widget-cold-widget.png" width="380" alt="Androidエミュレーターの週ウィジェット。月曜2限と火曜1限に授業の枠があり、長い授業名は省略表示">

4. アプリのプロセスを完全終了して通常ランチャーから開き直します。ホームの週ウィジェットから月曜2限を開くとC207、火曜1限の「Academic English」を開くとB203です。火曜1限の読み上げラベルもB203のままでした。

<img src="assets/local-acceptance/android-f15-widget-cold-detail.png" width="380" alt="Androidエミュレーター。再起動後に週ウィジェットの月曜2限を押すと同じ授業詳細でC207を表示">

<img src="assets/local-acceptance/android-f15-widget-other-detail.png" width="380" alt="Androidエミュレーター。別の火曜1限を週ウィジェットから開くとAcademic EnglishとB203を表示">

### 4×4のセルで教室を読む

ソース `c33c5ae483d7d17525ed3627c9b8a0ab7c5fd45a` の署名候補APK（SHA-256 `2153ea03e1bdf7eac9f008653a4b2bc6a596355c4b59c015e2b0cb24e0df1ed3`）を、Android 16（API 36、x86_64）エミュレーターの通常ランチャーで確認しました。上の手順の f15 と、授業日の通知検収用の固定版 5c6 は、それぞれ別のAPKです。

1. 「見本を試す」を選び、設定の「ウィジェット」で表示内容を「教室」にして初回更新します。Androidホームに4×4の週ウィジェットを追加します。月曜2限の長い授業名は1行で省略され、下の行にA101が表示されます。火曜1限にはB203が見えます。Androidが公開するアクセシビリティラベルには省略前の授業名、教室、曜日と時限が入ります。例は「アルゴリズムとデータ構造Ⅰ、A101、月曜2限」と「Academic English、B203、火曜1限」です。

<img src="assets/local-acceptance/android-widget-room-baseline-widget.png" width="380" alt="Androidエミュレーターの4×4週ウィジェット。長い授業名の下に月曜2限はA101、火曜1限はB203">

2. 月曜2限を押して詳細を開き、「授業を編集」でA101をC207に変えて「保存」し、Androidホームに戻ります。保存後の手動更新は0回です。保存タップから8.1秒後の最初の観測で、セルとアクセシビリティラベルがC207に変わりました。火曜1限のB203は同じでした。切り出したウィジェット領域で変わった556画素はすべて月曜2限の教室の文字部分に収まりました。
3. アプリのプロセスを完全終了し、通常ランチャーで起動し直します。ホーム上のウィジェットの画素は更新直後と一致しました。月曜2限と火曜1限をそれぞれタップし、「授業詳細」でC207とB203を確認します。

<img src="assets/local-acceptance/android-widget-room-cold-widget.png" width="380" alt="Androidエミュレーターの再起動後の4×4週ウィジェット。月曜2限はC207、火曜1限はB203">

<img src="assets/local-acceptance/android-widget-room-cold-detail.png" width="380" alt="Androidエミュレーター。月曜2限を押して開いた授業詳細にC207と表示される">

<img src="assets/local-acceptance/android-widget-room-other-detail.png" width="380" alt="Androidエミュレーター。火曜1限を押して開いた授業詳細にAcademic EnglishとB203が表示される">

4. 設定の「ウィジェット」を「授業名のみ」に変え、手動更新します。画面と両セルのアクセシビリティラベルから教室が消え、月曜2限・火曜1限は引き続きラベルに含まれます。

<img src="assets/local-acceptance/android-widget-room-title-only-widget.png" width="380" alt="Androidエミュレーターの授業名のみの表示。月曜2限と火曜1限に授業名が残り、教室は表示されない">

ホスト側では `apps/mobile/android` から次を実行しました。週ウィジェットの3件（曜日・日本語の教室名、空きセル・表示切り替え、360 dpでの表示）と、既存のネイティブ境界の6件が成功しました。

```powershell
.\gradlew.bat :app:testStagingDebugUnitTest --tests "*WeeklyTimetableWidgetTest" --tests "*NativeScopeFenceTest"
```

### 課題一覧の修正候補で週ウィジェットの差分を確認

署名APK `2153ea03…` と `a8c5b02c…` は、解凍した601項目のうち592項目がバイト一致しました。DEX全24個、Androidの `res/` 全424項目、マニフェスト、リソーステーブルは一致しています。Flutterの実行ライブラリとアイコンフォントなどには差があるため、上のホーム実画面と更新時間は `2153ea03…` の観測です。

`a8c5b02c…` と同じソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b` で、上のGradleコマンドに `--offline --no-daemon --max-workers=2` を付けて追試しました。Android JVM上で週ウィジェット3件とネイティブ境界6件が成功しました。

## 予定を取り消して共通の空きコマを戻す

ソース `dec07f3253c3340ee81f480899c8ac7fc86209c2` のWindows Flutterで、通常の予定作成・編集画面とグループの共通空き時間検索を操作しました。架空の学生A・Bは専用ローカルSupabaseの別々の認証セッションを使いました。実測日は2026年11月29日、日本時間です。

1. 同じグループにA・Bを入れ、Bの共有範囲を「予定ありのみ」にします。Aの個人予定を09:40〜10:00、Bの共有予定を09:30〜10:15、Bの架空授業を08:20〜09:00と11:00〜11:30に設定します。Aは「グループ詳細」→「メンバーの共通空き時間を検索」で2人を対象にします。08:20〜11:30（開始500分・終了690分）・必要時間30分で検索すると、09:00〜09:30と10:15〜11:00が表示されます。
2. Bは個人予定の作成画面で10:15〜11:00を指定し、架空の予定名・場所・メモを入力して「予定ありのみ」で保存します。同期キューからサーバーへ反映された後、Aが同じ条件で検索し直すと09:00〜09:30だけが残ります。Aの画面と取得した検索・一覧データに、Bが入力した予定名・場所・メモはありませんでした。

<img src="assets/local-acceptance/windows-group-roundtrip-b-busy-form.png" width="420" alt="Windows FlutterのBの作成画面。10時15分から11時の予定を予定ありのみに設定する">

<img src="assets/local-acceptance/windows-group-roundtrip-a-busy.png" width="420" alt="Windows FlutterのAの検索結果。Bの保存後は9時から9時30分だけ表示される">

3. Bがカレンダーの「日」を選び、同じ予定の「この予定を削除」→「削除」を押します。保存と削除のそれぞれで、アプリの同期キューを処理しサーバーで1件ずつ反映されたことを確認しました。実測ではWindows Flutterの試験から製品の同期処理を呼び出しました。

<img src="assets/local-acceptance/windows-group-roundtrip-b-cancel.png" width="420" alt="Windows FlutterのBの通常編集画面。予定の削除を確認し、同期キューに保存されると表示">

4. Aが同じ条件で再検索すると10:15〜11:00が戻り、09:00〜09:30も同じままです。元の授業2件、授業時刻2件と既存予定2件のサーバー保存値を前後で照合し、変化なしを確認しました。取り消した予定の有効行は0件で、削除済みの行は1件です。

<img src="assets/local-acceptance/windows-group-roundtrip-a-restored.png" width="420" alt="Windows FlutterのAの検索結果。削除と同期の後は9時から9時30分と10時15分から11時が表示される">

### 課題の追加ボタンを修正したソースで追試

署名候補 `a8c5b02c…` と同じソース `fcc48ef046cdfecfea43db3901a57ff7a4fc369b` のWindows Flutterで、上の手順を別の架空アカウント2つで追試しました。保存・同期で10:15〜11:00だけが候補から外れ、削除・同期で戻りました。Aの画面と検索・一覧データにBの予定名・場所・メモは出ず、サーバーで削除済み1件・有効な重複0件でした。前後の授業・時限・既存予定は各2件とも一致しました。

追試で撮影した5画面は前回の原本と全画素が一致したため、上の画像を使っています。この追試はWindows Flutterの製品画面と専用ローカルSupabaseで行いました。
