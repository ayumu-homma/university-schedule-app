# 検証範囲と再現手順

## 2026-11-29の見出し修正版

固定ソース `2880a3991b018954bb32f419311f77149c23a99c` をWindows上のFlutter 3.44.4 / Dart 3.12.2で検証しました。リポジトリのローカルテスト一覧145ファイルで **869件成功・0件失敗・3件スキップ**。スキップは未配布の保存データを使う2件と、任意の旧デモ保存データを使う1件です。接続用の入力が必要な24ファイルは別スイートです。

依存解決とDriftの生成後、`apps/mobile` から次を実行すると、今回と同じローカル対象を1並列で試験できます。

```powershell
$tests = @(python ../../scripts/run_flutter_local_tests.py --list |
  Where-Object { $_ -match '^test/.+_test\.dart$' })
flutter test --no-pub --enable-vmservice --concurrency=1 --reporter expanded @tests
```

[別アカウント間の4段階共有](LOCAL_ACCEPTANCE_WALKTHROUGH.md#見出し修正版の同じabでの切り替え)は、同じソースを専用ローカルSupabaseにつないだWindows Flutterで実測しました。[同ソースのAndroid接続版](LOCAL_ANDROID_FIXED_SHARING.md)では、別アカウントの通常閲覧画面で4段階と非公開に戻した後を確認しました。以下の[Android接続版の両順](LOCAL_ACCEPTANCE_WALKTHROUGH.md#見出し修正版のandroid-2台での再接続と競合)は、同一アカウントの2端末です。固定配布版の通常操作と実物Pixel 7aの件数測定は[個別の記録](LOCAL_DEMO_FIXED_REGRESSION.md#見出し修正版での通常入口の再検証)を参照してください。この配布版の授業日の自然通知は未測定です。

## 2026-11-28の候補版

候補ソース `7aa44bb2ba9463f4a76ea0a27d905e18d9adef57` には、空きコマ計画、Androidの通知とウィジェット遷移、ストレージ復旧、認証の自然失効時の復帰処理が含まれます。

- Flutter 3.44.4 / Dart 3.12.2。通常Flutterスイート142ファイルで856件成功、3件は未配布の既存fixture条件でスキップ。静的解析は指摘0件。共通domain 93件、Android JVM/Robolectric 70件成功。
- ローカルSupabaseで共有のpgTAP 26件とグループ空き時間のpgTAP 36件が成功。架空の2アカウントで、共有4段階の実応答とWindows Flutter画面を確認しました。グループ空き時間は所属メンバー2人が取得でき、グループ外のアカウントはHTTP 403でした。
- 固定接続版のAndroid画面でも、架空の別アカウントが共有範囲4段階と非公開へ戻した後の0件を確認しました。09:00〜11:00、最小30分の共通空きコマ検索は、共有された09:30〜10:15を除いて09:00〜09:30、10:15〜11:00を表示しました。
- Android API 36のエミュレーター2台で、接続用APK `443fff792481…` の復帰順を逆にして追試しました。競合した側は再起動しても同じ未同期編集と競合を保持しました。「サーバー版を使用」の後、Aが先の課題は18:00、Bが先の課題は19:00になり、両方ともrevision 2、作成1件・更新1件でした。
- 認証修正の候補では、接続用のローカルSupabase試験2件が通りました。修正前のAndroidでは、自然失効後にオフラインで冷起動すると授業タブへ進めず、オンラインの冷起動ではセッション更新と1件の再送を確認しました。修正版のエミュレーターでは発行から3671秒後、機内モードの冷起動で課題の20:00と同じ未送信項目を表示しました。回線復帰後に同じセッションが自動更新され、20:00への変更でサーバーのrevisionは3から4へ進み、再処理後も4でした。
- 配布候補と実行時のソース・依存289件を照合したローカル接続APK `443fff792481fe2ebeb8ad8cc4c5507e0aa84b0baea8d1cd8a90994ff893c7bb` でも、API 36エミュレーターの期限前後・接続可否の4条件を追試しました。期限前は18:00の未送信編集を保持し、オンライン冷起動でrevision 2に1回反映しました。期限後のオフライン冷起動は発行から3699秒で、編集19:00と同じ未送信項目を表示し、サーバーは18:00・revision 2のままでした。3744秒でのオンライン冷起動で、同じ認証セッションが自動更新されて19:00・revision 3となり、追加更新は0件でした。
- 実物のPixel 7a（Android 16 / API 36）では、ローカルデモProfile APK `324257c9f27…` で、正確なアラームを許可した3回すべてが、通常予約から通知、Today、授業詳細まで一致しました。先行APK `1b15db19527b…` の概算精度による初回は、観測期限後の到着で不合格でした。配布候補の署名・内容検査とAndroidエミュレーターでの通常起動も確認しました。
- 資料取り込みはDeno 2.9.5で `deno test --no-lock supabase/functions/document-import` を実行し、67件が成功しました。候補の検証、模擬プロバイダーの入出力、保存先の認可を確認するテストです。
- GitHubの専用ブランチを新規取得し、依存の固定、Drift生成、実行時入力289件の照合、静的解析を再実行しました。入力の差は0件、静的解析の指摘も0件。対象を絞ったFlutterテスト9ファイルは62件成功、未配布の任意fixtureによるスキップ1件でした。

[架空データで追試する手順](LOCAL_ACCEPTANCE_WALKTHROUGH.md)に操作、画面と期待結果を記録しています。

2026-10-12の公開用クリーンコピーを対象にした検証です。版ごとにタグとCIでソースを特定します。各テストの生ログ、入力hash、時刻、終了コードは非公開で保全し、ここには安全な要約を掲載します。

## v1.1 Academic UIの検証

Today・時間割・課題とテスト、共通テーマとナビゲーションを変更しています。[デザイン](UX_DESIGN_SYSTEM.md)と[公式資料のUX調査](UX_RESEARCH_V1_1.md)を参照してください。v1.0の成功を変更後の成功として数えていません。

- PASS：Flutter 3.44.4 / Dart 3.12.2、lockfile準拠の依存取得、Drift生成、全体format、fatal infos/warnings付き全体analyze。
- PASS：最終修正後の通常Flutter140ファイル、849成功・3スキップ。スキップは以下のv1.0と同じ未配布fixture条件です。24件の接続fixtureファイルは別スイートを維持しています。修正前843・847成功の記録とは区別しています。
- PASS：実際のRiverpod controller・Drift一時DB・画面を使うHome→Today→時間割→授業詳細→課題提出→Undo→試験→Homeのwidget統合。提出状態とoutboxのsubmit/updateを確認。ホスト型Authや端末E2Eとは別です。
- PASS：主要画面の360/412dp、タブレット幅、横向き、200%日本語、明暗テーマ、キーボード、安全領域、48dp操作領域、semantics、reduced motion。各テストでMediaQueryのサイズも実際の描画サイズに合わせています。週の省略表示はタップ後に全文を確認します。
- PASS：時間割の選択・管理シートからアカウント文脈が消えた際の即時非表示と操作停止、時刻未設定、曜日で異なる時刻の正確な表示、全体の締切件数からの課題フィルタ解除。独立した読取専用レビューの指摘を修正し、再レビューしました。
- PASS：課題・テストの各モードは件数の意味・選択状態・有効な読み上げ操作を持つ1ノード。提出ボタンの読み上げからの1回だけの呼出しと更新中の無効状態を検証。root messengerを保った画面遷移、および画面Stateを保ったアカウント・学期等の文脈変更後に、遅延した成功・失敗の通知を表示しない回帰も含みます。
- PASS：shared_domain91テスト、format/analyze。Android staging local/demo APK（1.1.0+2）をローカルで生成。公開予定差分のGitleaks、相対リンク・版・公開ファイル検査、actionlint。

- PASS：Android JVM/Robolectricは13 XML suite・68成功、failure/error/skip0。専用API36 x86_64 AVD（Pixel7、SwiftShader、debug）をv1.0から更新し、起動前の合成DB関連4ファイルが同じ内容で保持されることを確認。Home/Today、日・週、全文選択、授業詳細、課題の提出・Undo、試験への往復と、オフライン再起動後の復元を確認しました。最終の文脈ガードを含むAPKでも提出・Undoと、各モード・提出ボタンが1つの有効な読み上げノードになることを再確認しています。
- PASS：AVDの200%文字・ダーク・横向きで、スクロールして授業・選択の全文と詳細操作へ到達。合成before/after画像は[比較資料](UX_ACCEPTANCE_V1_1.md)へ保存し、内容とメタデータを監査しました。描画を変更しない後続の非同期ガードと、画像で確認するレイアウトの証拠は分けています。

公開commitに対応するfresh CIは[Actions](https://github.com/ayumu-homma/university-schedule-app/actions)を正本にします。ローカルDocker engine停止のためSQLは新規CI環境で検証します。以下のv1.0の端末・CI結果をv1.1受入へ代用しません。実ユーザーの比較調査、物理端末profileによる性能改善、TalkBackの実機操作は未測定です。

## v1.0.0の必須と結果（保全した基準）

実行前に必須と別途検証を分類しました。依存取得・生成、静的解析・format、通常Flutter unit/widget、共通domain、Android local/demo buildと可能なJVM/起動、管理画面lint/test/build、Edge、使い捨て環境のSQL/権限、安全監査を必須としています。

- PASS：Flutter 3.44.4 / Dart 3.12.2、lockfile準拠の依存取得、Drift生成、format、fatal infos/warningsを有効にした全体analyze。
- PASS：通常Flutter unit/widgetは135ファイル、811成功・3スキップ。保持DBのschema18 fixtureを必要とする2ケースと、過去の保存領域snapshotを必要とする1ケースは、fixture非配布のため既存の条件どおりskip。24件の接続fixtureファイルは別スイートとしてソースを維持。
- PASS：shared_domainは91成功、format/analyze、lockfile準拠の依存取得。
- PASS：管理画面のnpm ci、lint、Next.js build、既存6ファイルの14テスト（13 unit + 1合成HTTP）。HTTPは専用loopbackサーバーに架空の公開文面を渡して検証し、プロセスを終了します。WindowsローカルはNode24.15.0、CIはNode22。
- PASS：Deno2.9.7によるEdge format/lint/checkと168テスト。実サービス接続の成功ではありません。
- PASS：配備ガード・migration計画・資料AI smoke入口・物理Android入口の契約テスト。実配備・実AI・実機の成功ではありません。
- PASS：Android local/demo APK（1.0.0+1）を生成。JVM/Robolectric68件成功・failure/error/skip0。新規専用API36 AVDにインストールし、合成Auth、Home/Today、時間割の日/週表示、課題、提出済みを記録する導線、再起動後の表示を確認。物理端末や接続E2Eとは別です。
- ENV_BLOCKED（ローカル）/ PASS（公開CI）：ローカルDocker engineは停止。GitHub-hosted専用入口に環境変数を偽装せず、新規Public CI DBでmigration・upgrade・lint・実行権限、58 pgTAPファイル・1475 assertion、別の実COMMIT検査、ローカルAuth/API同期統合1ケースを検証しました。
- PASS：未認証HTTPでREADME・主要文書・全掲載画像の14項目を取得し、公開commitのbytesと一致。認証helperを使わない新規cloneからlockfile依存取得・Drift生成も成功。
- CIの正本は[Actions](https://github.com/ayumu-homma/university-schedule-app/actions)と[v1.0.0 Release](https://github.com/ayumu-homma/university-schedule-app/releases/tag/v1.0.0)です。full auditは下記のFAILを保持し、全CI greenを主張しません。Windows実測とfresh Linux checkoutの結果を区別します。

## 管理画面の依存監査

修正版のあるNext.js15.5.27、sharp0.35.5、source-map-js1.2.2へ限定して更新し、lockfileを固定しました。lint・既存テスト・buildを再検証しています。

`npm audit --audit-level=high`は**FAIL**です。残る5件のHigh表示は[GHSA-vfj7-8cjw-p6xm](https://github.com/advisories/GHSA-vfj7-8cjw-p6xm)に起因する開発用の依存経路（eslint-config-next → @next/eslint-plugin-next → fast-glob → micromatch → braces3.0.3）です。2026-10-12時点で修正版がありません。npmが提案する強制ダウングレードは採用していません。

補助検証の`npm audit --omit=dev --audit-level=high`は**PASS、0 vulnerabilities**。production依存グラフとNextのserver output traceにはbraces/micromatch/fast-globがありません。pluginの唯一のfast-glob呼び出しは`settings.next.rootDir`を扱いますが、リポジトリの固定ESLint設定にはその設定がなく、既定のcwdを使います。アプリのAPI/フォーム入力はlintへ渡しません。

この未修正依存を含む設定を未審査PRから自動実行しないよう、公開CIの入口はmainへのpushと手動dispatchです。すべての通常検証を保持し、full auditは独立したFAILのジョブで報告します。全CI greenやfull audit合格を主張しません。次の依存変更、upstream修正版、lint rootDir変更、外部PR自動実行の再導入時に再評価します。本番Webホストとしての受入は対象外です。

## 再現コマンド

リポジトリ直下からPowerShellで実行します。Python3、Flutter/Dart、JDK21、Android SDK、Nodeを用意してください。

```powershell
Set-Location packages/shared_domain
dart pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
dart analyze
dart test
Set-Location ../../apps/mobile
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
dart format --output=none --set-exit-if-changed lib test tool_tests integration_test
flutter analyze --fatal-infos --fatal-warnings
python ../../scripts/run_flutter_local_tests.py --list
python ../../scripts/run_flutter_local_tests.py --coverage
flutter build apk --flavor staging --debug `
  --dart-define=APP_ENV=local `
  --dart-define=APP_DEMO_MODE=true `
  --dart-define=APP_DEEP_LINK_SCHEME=unischedule-staging
Set-Location android
./gradlew.bat :app:testStagingDebugUnitTest --no-daemon
Set-Location ../../admin
npm ci
npm run lint
npm run build
node scripts/run-local-tests.mjs
npm audit --omit=dev --audit-level=high
npm audit --audit-level=high
```

最後のfull auditは上記の既知dev依存により非ゼロで終了します。成功したと読み替えないでください。通常のまとめ入口`./scripts/verify_portfolio.ps1`も同じ失敗を返します。`-SkipAndroid`を明示した場合、AndroidはNOT_RUNと表示し受入を主張しません。

EdgeはDeno2.9.7を使用します。

```powershell
deno fmt --check supabase/functions/university-email-verification supabase/functions/email-import supabase/functions/document-import supabase/functions/notification-dispatcher
deno lint supabase/functions/email-import supabase/functions/document-import
deno check supabase/functions/university-email-verification/index.ts supabase/functions/email-import/index.ts supabase/functions/document-import/index.ts supabase/functions/notification-dispatcher/index.ts
deno test --allow-env supabase/functions/university-email-verification supabase/functions/email-import supabase/functions/document-import supabase/functions/notification-dispatcher
```

SQLの`scripts/run_supabase_sql_ci.sh`は新規GitHub-hosted DB専用です。migration適用、privileges-only検査、upgrade、lint、pgTAP、実COMMIT assertionをCIで実行します。保持DBへのreset/migrationは通常手順に含めません。接続Android E2Eは[手動workflow](../.github/workflows/connected-e2e.yml)に残し、自動・通常受入とは区別します。

通常runnerはSQLite待機を検証するため`--enable-vmservice`を使います。合成一時DBをPython別プロセスでロックし、待機と解放後の完了を確認します。Linuxの待機2ケースだけCPU profilerを一時停止して復元する既存の処理を維持します。端末OSの配送や既存DB受入ではありません。

## 過去の証拠と別途検証

2026-09-29開発版：Flutter802成功・1スキップ、共通domain91成功、Android JVM68成功。2026-09-30：時間割UIの限定8テスト、APK起動・撮影。これらは当時の入力と環境の記録で、今回の必須テスト成功には代用していません。

NOT_RUN / 未受入：Android接続E2E、物理Android/OEM、iOS/macOS、ホスト型Supabase/Auth/SMTP/OAuth、実AI、実FCM/APNs、production署名、本番運用・ストア受入。資料デモはfake adapterです。秘密スキャンやコマンド成功だけで安全性・全製品完成を断定しません。
