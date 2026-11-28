# Android接続版で共有4段階を確認する

配布版と同じソース `2880a3991b018954bb32f419311f77149c23a99c` から作ったローカル接続用APK `2870edee90993dc4afb6503d50339da8464f6abd393edc051b4e0fd84db244b1` を、Android 16（API 36、x86_64）のエミュレーター1台で使用しました。端末の割当は1,536 MiB、2コア、GPUはホストです。配布APKのSHA-256は `5c6c25b0d8b85bb1bbbbefd4ca53ebdc26cc080ab29f6ce00e1bd8b917c7e4e3` です。

## 準備と操作

```powershell
git clone --branch codex/uni-schedule-r2-exam-count https://github.com/ayumu-homma/university-schedule-app.git
Set-Location university-schedule-app
git switch --detach 2880a3991b018954bb32f419311f77149c23a99c
Set-Location apps/mobile
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
```

再ビルドしたAPKの識別子は署名や設定によって変わります。接続用のローカル設定で `flutter build apk --debug --flavor staging` を実行し、対象のエミュレーターにインストールします。

1. [実バックエンドへの接続設定](SETUP.md#実バックエンドとの接続)と[Android接続ビルドの例](../apps/mobile/README.md)を参照し、専用のローカルSupabaseで起動します。
2. 架空の所有者Aと閲覧者Bを別アカウントで作り、友だち関係を承認します。Aの表示名は「架空の時間割友だち R2」です。Aに11月29日09:30〜10:15の予定「架空の共同演習 R2」を登録し、場所に「合成教室 B205」、メモに「架空の実習準備」を入れます。
3. [所有者側の4段階と接続テスト](LOCAL_ACCEPTANCE_WALKTHROUGH.md#見出し修正版の同じabでの切り替え)に従ってAのBに対する公開範囲を更新します。今回、所有者Aの段階切替は専用DBで架空のAとして通常の `set_friend_visibility` RPCを呼び出す試験用データ操作で行いました。閲覧者Bのログインと取得は実際のローカルSupabaseにつなぎました。
4. エミュレーターの通常ランチャーから起動し、Bとして「共有」から架空の友だちを選び、「友だちの時間割」を開きます。公開範囲を変更するたびに開き直します。「共有予定を確認できません」が出た場合は、表示された「再読み込み」を押してから表示を確認します。初回試験では、画面の読み取り直後にエラー表示へ変わり、撮影画像と一致しない場面があったため、その画像を外して撮り直しました。

## エミュレーターの観測

| Aの設定 | Bの通常画面 |
| --- | --- |
| 非公開 | 「共有されている予定はありません」。予定0件 |
| 予定ありのみ | 09:30〜10:15と「予定あり」。科目名、教室、メモは表示されない |
| タイトルのみ | 09:30〜10:15と「架空の共同演習 R2」。教室とメモは表示されない |
| 詳細まで | 09:30〜10:15、架空の共同演習 R2、合成教室 B205、架空の実習準備 |
| 非公開に戻す | 「共有されている予定はありません」。専用DBの閲覧応答も0件 |

撮影範囲はアプリ画面のうち判定に必要な領域です。

### 非公開

<img src="assets/local-acceptance/r2-5c6-android-viewer-private.png" width="380" alt="Androidエミュレーター。最初の非公開では共有されている予定はありませんと表示">

### 予定ありのみ

<img src="assets/local-acceptance/r2-5c6-android-viewer-busy-only.png" width="380" alt="Androidエミュレーター。9時30分から10時15分の予定あり。科目名、教室、メモの表示なし">

### タイトルのみ

<img src="assets/local-acceptance/r2-5c6-android-viewer-title-only.png" width="380" alt="Androidエミュレーター。時刻と架空の共同演習 R2。教室、メモの表示なし">

### 詳細まで

<img src="assets/local-acceptance/r2-5c6-android-viewer-full.png" width="380" alt="Androidエミュレーター。時刻と架空の共同演習 R2、合成教室 B205、架空の実習準備を表示">

### 非公開へ戻した後

<img src="assets/local-acceptance/r2-5c6-android-viewer-private-again.png" width="380" alt="Androidエミュレーター。非公開へ戻した後も共有されている予定はありませんと表示">
