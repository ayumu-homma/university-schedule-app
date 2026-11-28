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
