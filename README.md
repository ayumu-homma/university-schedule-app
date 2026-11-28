# University Schedule App

大学生向けに、時間割・課題・試験・予定・共有をまとめて管理するFlutterアプリです。

**v1.1.0 — Academic UI / Source Release。** Today・時間割・課題とテストの導線を改善した、ソースと再現可能なローカルデモの公開版です。本番サービスやストア配信の完了を意味しません。公開履歴はv1.0から管理し、v1.0.0タグとReleaseを保全しています。

- 時間割を週・日表示で確認し、授業から課題や試験へ進めます。
- Todayの次の授業・教室・締切から、授業の完全な詳細や課題とテストへ進めます。
- 課題の締切と提出状態、試験、繰り返し予定と一回だけの例外を管理します。
- Driftに保存し、送信待ちの変更・再送・競合をSupabaseとの同期として処理します。
- 友だち・グループへの共有をPRIVATE / BUSY_ONLY / TITLE_ONLY / FULLで制御します。許可されない詳細はRPC側で返しません。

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

見本PDFの候補・原文照合と、別PDFの拒否・レビュー再開は [資料取り込みの追試](docs/LOCAL_DEMO_SAMPLE_PDF.md) に記録しています。見出し修正版の実測は [資料取り込みの再検証](docs/LOCAL_DEMO_SAMPLE_PDF.md#見出し修正版での資料取り込み) を参照してください。

[Android通常入口の再検証](docs/LOCAL_DEMO_FIXED_REGRESSION.md)では、同じ固定版の「今日」、提出・取消、時間割とホームウィジェット、空きコマ計画を再現できます。

## 実装と検証

初回導線を追加する前の試験対象ソースは `7aa44bb2ba9463f4a76ea0a27d905e18d9adef57` です。[架空データで追試する手順](docs/LOCAL_ACCEPTANCE_WALKTHROUGH.md)に、クリーン取得からのビルド、Androidデモの操作、画面ごとの合格条件をまとめています。[Pixel 7aの実測](docs/LOCAL_ACCEPTANCE_WALKTHROUGH.md#google-pixel-7a実機android-16--api-36の実測)には、その2版の予約・到着時刻を掲載しています。

[今回の検証と再現コマンド](docs/TESTING.md)を参照してください。既存の通常unit/widgetスイート、共通domain、Android JVM/Robolectric、管理画面、Edge、SQL/権限を層ごとに記録します。公開ソースのCIは[Actions](https://github.com/ayumu-homma/university-schedule-app/actions)で確認できます。コマンド成功から実機や全製品の受入を推測しません。

2026年9月29日の開発版にはFlutter 802成功・1スキップ、domain 91成功、Android JVM68成功の記録がありました。これは過去の証拠です。今回の公開版の結果とは区別します。

先行した配布候補 `324257c9f27…` は、実物Pixel 7aで通常の予約からTodayと授業詳細までの朝通知を3回確認しました。[実物Pixel 7aの朝通知](docs/LOCAL_ACCEPTANCE_WALKTHROUGH.md#google-pixel-7a実機android-16--api-36の実測)

見出し修正版 `5c6c25b0d8b…` は、Androidエミュレーターでの通常操作と、実物Pixel 7aの開始時・OS最大文字での件数とタブ切替を確認しました。この版での授業日の自然な朝通知は未確認です。[Android通常入口の再検証](docs/LOCAL_DEMO_FIXED_REGRESSION.md#見出し修正版での通常入口の再検証) · [実物Pixel 7aでの件数と切り替え](docs/LOCAL_DEMO_FIXED_REGRESSION.md#実物pixel-7aでの件数と切り替え)

見出し修正版と同じソースのWindows Flutterでは、別アカウントの4段階共有を確認しました。別途作成したAndroid接続用APK `2870edee909…` では、同一アカウント2端末で再接続の両順を確認しました。[Windowsでの共有4段階](docs/LOCAL_ACCEPTANCE_WALKTHROUGH.md#見出し修正版の同じabでの切り替え) · [Androidでの共有4段階](docs/LOCAL_ANDROID_FIXED_SHARING.md) · [Androidでの再接続と競合](docs/LOCAL_ACCEPTANCE_WALKTHROUGH.md#見出し修正版のandroid-2台での再接続と競合)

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
