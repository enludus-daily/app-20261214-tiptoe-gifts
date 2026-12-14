# App Store 提出の準備

> 名前・説明・キーワードなどの正本は `docs/app-store.json`（`.github/workflows/asc.yml` の metadata が App Store Connect に API で入れる）。ここは審査の危険と、本人がすることの記録。

| 項目 | 内容 |
|---|---|
| Bundle ID | com.enludus.daily.036 |
| アプリ名 | しのび足の配達 / Tiptoe Gifts |
| サポート URL | https://github.com/enludus-daily/app-20261214-tiptoe-gifts/issues |
| プライバシーポリシー URL | https://github.com/enludus-daily/app-20261214-tiptoe-gifts/blob/main/PRIVACY.md |
| 年齢区分の答え | すべて「なし」（暴力・恐怖・ギャンブル・Web 閲覧・生成 AI・ユーザー間のやりとりなし。見つかっても「!」が出るだけ）→ 4+ の見込み。本人が入力 |
| 輸出コンプライアンス | `ITSAppUsesNonExemptEncryption = NO`（標準の暗号だけ。ビルドの答えは asc が NO で入れる） |

## 審査の危険

- 4.3(b) の種類に当たらない理由：懐中電灯・占い・単純なタイマーなどではなく、手で選んだ 30 軒＋60 軒のパズル。前日までのアプリ（物理のはじき・リズム・配管など）と仕組みも見た目も違う（ターン制の見張りの光・上から見た夜の家）
- 既存のアプリとの意味のある違い：冬の贈り物のアプリは脱出・ランナー・泥棒が多い。ここは見張りの光を 1 手ずつ読む決まったパズルで、全軒に最短の手数があり、家の物（きしむ床で犬の向きを変える・こたつ・ついたて）が考えどころ
- 長く使える価値（4.2）：今夜の一軒（60 軒が毎晩かわる）・続けた夜・町の灯り・最短への挑戦（星 3）
- 他社の名前・商標・見た目を使っていないか：使っていない（サンタの名前・服も使わない。主人公は赤いマフラーの小さな影）
- Apple Intelligence を使う場合、使えない端末での動き：使わない

## 収益の道筋（本人が選ぶ）

- 買い切りの Pro ¥480（`docs/products.json`、StoreKit 2）。11〜30 軒目・足あと（ヒント）・マフラーの色
- 理由：README の「課金」（比べた表と勝算の表）。核は無料、払う前に足あとを 1 回試せる

## App プライバシーの答え（下書き。申告は本人。公開 API がない）

- データの収集：**なし**（根拠：通信しない、解析・広告 SDK なし、保存は端末の UserDefaults だけ）
- トラッキング：なし
- Privacy manifest：`App/Resources/PrivacyInfo.xcprivacy`（UserDefaults: CA92.1）

## スクリーンショット

CI の artifact `screenshots`（iPhone Duo のシミュレータ）。足りない画面は本人と相談。

## 本人がすること

- [ ] App プライバシーを申告する（API がない）
- [ ] 年齢区分を答える
- [ ] TestFlight で動作を確かめる（内部テストのグループ `daily-internal` に自動で配信される）
- [ ] スクリーンショットを確かめる
- [ ] 審査に提出する
