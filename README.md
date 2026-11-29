# University Schedule App

大学生向けに、時間割・課題・試験・予定・共有をまとめて管理するFlutterアプリです。

**v1.1.0 — Academic UI / Source Release。** Today・時間割・課題とテストの導線を改善した、ソースと再現可能なローカルデモの公開版です。本番サービスやストア配信の完了を意味しません。公開履歴はv1.0から管理し、v1.0.0タグとReleaseを保全しています。

- 時間割を週・日表示で確認し、授業から課題や試験へ進めます。
- Todayの次の授業・教室・締切から、授業の完全な詳細や課題とテストへ進めます。
- 課題の締切と提出状態、試験、繰り返し予定と一回だけの例外を管理します。
- Driftに保存し、送信待ちの変更・再送・競合をSupabaseとの同期として処理します。
- 友だち・グループへの共有をPRIVATE / BUSY_ONLY / TITLE_ONLY / FULLで制御します。許可されない詳細はRPC側で返しません。 [公開範囲を決める画面](docs/LOCAL_ANDROID_OWNER_SHARING_NOTICE.md)

**技術:** Flutter / Dart、Riverpod、go_router、Drift / SQLite、Supabase Auth / PostgreSQL / RLS / RPC / Realtime、Next.js / React、Android Kotlin、iOS Swift / WidgetKit。Realtimeは再取得を早める補助です。

## 実画面

<p align="center"><img src="docs/assets/screenshots/v1.1/after-timetable-day.png" width="360" alt="v1.1の架空デモ時間割：科目、教室、時限と授業時間" /></p>

<p align="center">
<img src="docs/assets/screenshots/v1.1/after-today.png" width="230" alt="v1.1の架空データを使うToday概要と締切" />
<img src="docs/assets/screenshots/v1.1/after-assignments.png" width="230" alt="v1.1の課題とテストの切替、締切と提出状態" />
</p>
<p align="center">
<img src="docs/assets/screenshots/06-document-upload.png" width="230" alt="資料候補の取り込みデモの入口" />
<img src="docs/assets/screenshots/07-document-candidates.png" width="230" alt="合成抽出候補を確認して登録する画面" />
</p>

Androidエミュレーターの実画面です。架空データを使用し、資料抽出はdeterministic fake adapterです。実AIや本番接続の実績ではありません。[before/afterと操作](docs/UX_ACCEPTANCE_V1_1.md)、[撮影の由来と制約](docs/assets/README.md)

## 最短のローカルデモ

Flutter **3.44.4** / Dart **3.12.2**、実行用**JDK 21**、Android SDK、Python 3を用意します。リポジトリ直下からPowerShellで実行してください。AndroidのJava/Kotlinコンパイル対象は17です。

```powershell
Set-Location apps/mobile
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
flutter build apk --flavor staging --debug `
  --dart-define=APP_ENV=local `
  --dart-define=APP_DEMO_MODE=true `
  --dart-define=APP_DEEP_LINK_SCHEME=unischedule-staging
```

出力は`apps/mobile/build/app/outputs/flutter-apk/app-staging-debug.apk`。`staging`はAndroidのflavor名で、この例はlocal/demoとして起動します。デモに実アカウント・Supabase・AI key・`.env`は不要です。依存物の取得にはネットワークを使います。自分で用意したデモ用端末では、同じdefineを付けた`flutter run -d <device-id> --flavor staging`で起動できます。

起動後は合成メール（例：`demo@example.test`）を入力し「メールで続ける」でデモに入ります。local/demoではfake Authを使用し、メール送信や外部ログインは行いません。

アカウント入力なしの初回起動を試すには、ビルド時に `--dart-define=APP_DEMO_FIRST_USE=true` を加えます。「見本を試す」か「自分の時間割を作る」を選びます。[初回起動・TXT・再計画の追試](docs/LOCAL_DEMO_FIRST_USE.md)

見本PDFの候補・原文照合と、別PDFを選んだ後のレビュー再開は、使用したソースとともに[資料取り込みの追試](docs/LOCAL_DEMO_SAMPLE_PDF.md)に記録しています。

[Android通常入口の再検証](docs/LOCAL_DEMO_FIXED_REGRESSION.md)では、「今日」、提出・取消、時間割とホームウィジェット、空きコマ計画を、操作ごとに記載した版で再現できます。 [カレンダーの締切と作業時間の比較](docs/LOCAL_DEMO_FIXED_REGRESSION.md#カレンダーで締切と作業時間を読む)では、日付境界と表示の違いをWindows Flutterの画像で確認できます。

### 検証した候補をクリーン取得から再現する

課題一覧の追加ボタンを修正し、Android実機で2026年11月29日に操作したソースは `fcc48ef046cdfecfea43db3901a57ff7a4fc369b` です。実機で使った署名APKのSHA-256は `a8c5b02c4fc0427de5541add240511223999a2b0c6d07d30215565577ff4c134` です。PowerShellで新しい作業ディレクトリを作る手順です。

```powershell
git clone --single-branch --branch codex/uni-schedule-sync-contrast https://github.com/ayumu-homma/university-schedule-app.git uni-schedule-acceptance
Set-Location uni-schedule-acceptance
git switch --detach fcc48ef046cdfecfea43db3901a57ff7a4fc369b
Set-Location apps/mobile
flutter pub get --enforce-lockfile
dart run build_runner build
flutter build apk --no-pub --flavor staging --profile `
  --target-platform android-arm64,android-x64 `
  --split-debug-info build/acceptance-symbols `
  --dart-define=APP_ENV=local `
  --dart-define=APP_DEMO_MODE=true `
  --dart-define=APP_DEMO_FIRST_USE=true `
  --dart-define=APP_DEEP_LINK_SCHEME=unischedule-staging
```

出力は `build/app/outputs/flutter-apk/app-staging-profile.apk` です。Android 16のエミュレーター1台を接続し、`adb install build/app/outputs/flutter-apk/app-staging-profile.apk` で導入します。Androidのランチャーで `Uni Schedule (Staging)` を開き、「見本を試す」か「自分の時間割を作る」を選びます。再ビルドしたファイルのハッシュは、署名やビルド環境によって変わります。上記のSHA-256は掲載した実測時のAPKを識別します。

修正版ソースをGitHubからクリーン取得し、Flutter 3.44.4／Dart 3.12.2で依存をロックファイルどおりに復元し、Driftを生成して上記の手順で再ビルドしました。再ビルドAPKは `c13eb3a4f4780dd7a67acd4fdfda28f3ad7ac9c0be3756be905cb215206f3d1f`。署名v2と通常ランチャーの定義を確認しました。展開後は601項目中593項目が実機試験APKと一致し、差はGNU build IDだけが異なるJNIライブラリ6件と、コード領域・読み取り専用データなどが異なるDartアプリ本体2件です。

下記のFlutter試験は18件成功しました。再ビルドAPKの導入と操作は未測定です。通常ランチャーでの実機操作は、上記の実機試験APKの[課題一覧の記録](docs/LOCAL_DEMO_FIXED_REGRESSION.md#実物pixelで提出と取消と作成入口を確かめる)を参照してください。

```powershell
flutter test --no-pub --concurrency=1 `
  test/assignment_list_screen_test.dart test/personal_study_plan_sheet_test.dart `
  test/document_import_demo_pdf_test.dart test/document_import_date_only_test.dart
```

- [Androidの操作と実測](docs/LOCAL_DEMO_FIXED_REGRESSION.md)で、締切の提出・取消と再起動、25分＋50分の空き、最低30分で割付50分・不足40分、予定を埋めて戻す操作を確認できます。各節に使用した版と操作結果を記載しています。
- [資料取り込み](docs/LOCAL_DEMO_SAMPLE_PDF.md)で、見本PDFの原文と候補の比較、誤日付の修正、期限不明の見送り、公開日程をTXTに転記する手順を確認できます。
- [共有・空き時間・週ウィジェット](docs/LOCAL_ANDROID_OWNER_SHARING_NOTICE.md)で、2アカウントで共有範囲を変える操作と、Androidホームから教室を見る操作を確認できます。Windows Flutter、Androidエミュレーター、実物端末の結果には環境を記載しています。

## 実装と検証

初回導線を追加する前の試験対象ソースは `7aa44bb2ba9463f4a76ea0a27d905e18d9adef57` です。[架空データで追試する手順](docs/LOCAL_ACCEPTANCE_WALKTHROUGH.md)に、クリーン取得からのビルド、Androidデモの操作、画面ごとの合格条件をまとめています。[Pixel 7aの実測](docs/LOCAL_ACCEPTANCE_WALKTHROUGH.md#google-pixel-7a実機android-16--api-36の実測)には、その2版の予約・到着時刻を掲載しています。

[今回の検証と再現コマンド](docs/TESTING.md)を参照してください。既存の通常unit/widgetスイート、共通domain、Android JVM/Robolectric、管理画面、Edge、SQL/権限を層ごとに記録します。公開ソースのCIは[Actions](https://github.com/ayumu-homma/university-schedule-app/actions)で確認できます。コマンド成功から実機や全製品の受入を推測しません。

2026年9月29日の開発版にはFlutter 802成功・1スキップ、domain 91成功、Android JVM68成功の記録がありました。これは過去の証拠です。今回の公開版の結果とは区別します。

先行配布候補APK `324257c9…` では、実物のPixel 7aで土曜の授業前に通常予約からTodayと授業詳細までを3回確認しました。見出し修正版APK `5c6c25b0…` の授業日の自然な朝通知は未検収です。接続用ビルドの認証期限付近の冷起動と、2台のエミュレーターでの競合解決は、試験した版とともに[検証記録](docs/TESTING.md)に記載しています。

ホスト型Auth/SMTP/OAuth、実AI・FCM/APNs、iOS/macOS、production署名、本番運用とストア配信は未受入です。ローカル版では、UTF-8のTXTから指定形式の課題候補を端末内で読み取れます。冒頭の画像は旧版の合成候補です。GitHub Releaseはソースを掲載する方針です。

## ソースの見どころ

- [アーキテクチャ](docs/ARCHITECTURE.md)：ローカル保存、outbox、アカウント境界、公開範囲の投影。
- [要件とソース](docs/MVP_TRACEABILITY.md)：実装・テスト・外部受入の対応。
- [UX調査](docs/UX_RESEARCH_V1_1.md)、[デザインシステム](docs/UX_DESIGN_SYSTEM.md)、[編集可能な独自ワイヤーフレーム](docs/ux/wireframes.svg)。
- [セットアップ](docs/SETUP.md)：依存取得、生成、デモ、管理画面。
- [API](docs/API.md)、[セキュリティ](docs/SECURITY.md)、[公開前確認](docs/PUBLIC_RELEASE_CHECK.md)。
- [CHANGELOG](CHANGELOG.md)、[ROADMAP](ROADMAP.md)。

```text
apps/mobile/             Flutter、Android/iOS連携、unit/widget・接続テスト
apps/admin/              Next.js管理画面、削除・ポリシーWeb導線
packages/shared_domain/  公開範囲・空き時間・繰り返し等の共通ルール
supabase/                migration、RPC/RLS、Edge Functions、SQL/APIテスト
scripts/                 検証と手動受入の入口
```

## 権利と制作

ポートフォリオとしてソース公開。**オープンソースライセンスは未付与**です。GitHub規約に基づく閲覧・forkとOSS再利用許諾は区別します。[第三者のライセンス・権利表示](THIRD_PARTY_NOTICES.md)は維持しています。大学公認や実ユーザー運用実績を主張していません。

要求・優先順位・仕様判断を利用者が提示し、Codexが実装・テスト・調査・文書整備を支援しています。内部会話・実行ログ・個人用設定は公開資料に含めません。v1.1のUX設計は公式資料の比較と既存コードに基づくもので、実ユーザー調査ではありません。3D表現は2Dとの比較実験で必要性を判断します。
