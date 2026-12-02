# Smaho Deck 開発タスク

初版の完成条件は、同じWi-FiにつないだAndroidでWindowsホストのQRを読み、「メモ帳」をタップすると、そのPCでメモ帳が1回起動すること。最初の対象はWindows x64とAndroid。PCで定義した操作をFlutterから呼び出す。

| 順序 | 作業 | 依存先 | 完了の判定 | 現在 |
|---|---|---|---|---|
| 1 | GitHubフォークと開発ブランチ | GitHubログイン | 上流が `aniadev/android-stream-desk` のフォークを作り、ローカルの `origin` に登録する | 完了。[開発用フォーク](https://github.com/asuzuki2008/android-stream-desk)を `origin`、上流を `upstream` に登録 |
| 2 | Windowsホスト | 上流コード | EXEをビルドし、Windowsで設定画面を開いてアプリ起動ボタンを保存し、APK接続用QRを表示する | 既存ホストの画面ビルドとJSテスト成功。Windows x64 EXE生成済み。実機確認待ち |
| 3 | Flutter製Androidクライアント | ホストのQR・WebSocket仕様 | QR → 認証 → ページ表示 → ボタンID送信が動く。認証失敗・切断時はボタンを無効にする | 実装済み。静的解析とローカル通信テスト成功。デバッグAPK生成済み。カメラ実機確認待ち |
| 4 | 初回の配布用テストビルド | 1〜3 | 同一コミットからWindows EXEとAndroidデバッグAPKを取得する | 完了。[ビルド結果](https://github.com/asuzuki2008/android-stream-desk/actions/runs/46809358840)。コミット `083a66c` の両成果物を取得し、アーカイブのSHA-256を照合 |
| 5 | 自分の端末で往復確認 | 2〜4 | 下の手順で起動、切断、再接続を確認し、Windows・Androidのバージョンと結果を記録する | 未実施 |
| 6 | PCの記憶と切替 | 5 | 接続先の名前と認証情報を安全に保存し、再起動後も1タップで復帰。2ホスト間の切替中に前のPCへ操作が届かないことを確認する | 次の改修 |
| 7 | テーマと触り心地 | 5 | 同じ操作に2つの見た目を適用し、長押し・ドラッグ・スクロールで誤発火しないことを実機で確認する。音量の絶対値を扱う場合はPC側の取得・設定・応答も実装する | 次の改修 |

Macホストはタスク6の2台目として検証する。Ubuntu、iOSの署名と実機検証、ストア配信、販売用テーマの素材・ライセンス確認はその後の対象。

## 初版をビルドする

両方の開発キットをそろえずに試すには、フォークでGitHub Actionsを有効にして `feature/windows-android` をpushする。`Windows host and Flutter Android` が同じコミットから2つの成果物を作る。Windows側はWebView2のあるWindows 11 x64を想定し、Android側はデバッグ署名のAPKを使う。

手元で開発する場合は、WindowsホストにNode.js 22以降、pnpm 10、RustのMSVCツールチェーン、Visual Studio C++ Build Tools、WebView2が必要。Developer PowerShellでリポジトリ直下から実行する。

```powershell
pnpm install --frozen-lockfile
pnpm test
pnpm tauri build --no-bundle
```

Android側はFlutter 3.50.1、JDK 17、Android SDKを使用する。`flutter doctor` でAndroid toolchainが利用可能なことを確認してから実行する。

```powershell
cd mobile
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build apk --debug
```

Windows EXEは `src-tauri/target/release/`、Android APKは `mobile/build/app/outputs/flutter-apk/app-debug.apk` に生成される。

## 実機での受け入れ手順

1. Windowsホストを起動し、編集画面でアプリ起動ボタン「メモ帳」に `notepad.exe` を割り当てて保存する。
2. PCとAndroidを同じ信頼できるLANにつなぐ。Windows側でAPK接続用QRを表示する。接続はホストが案内するWebSocketポートを使用する。
3. AndroidにAPKを入れて「WindowsのQRで接続」を選び、カメラで読み取る。接続先と「接続済み」が表示され、Windowsに設定したページとボタン名が並ぶことを確認する。
4. メモ帳を1回押して、対象PCで1回起動することを確認する。スマホの振動は指の操作に対する反応。起動成功の判定はPCの実際の動作で行う。
5. PCのホストを終了し、切断後に操作ボタンが消えることを確認する。ホストを再起動し、Androidの「再接続」で同じデッキに戻れることを確認する。初版はペアリング情報をメモリに持つため、スマホアプリを終了した場合はもう一度QRを読む。

## 通信の実装箇所

Windows側の認証・レイアウト配信・ボタン実行は `src-tauri/src/websocket.rs`、QRの形式は `src/lib/apkConnectQr.ts`。Flutter側は `mobile/lib/deck_session.dart` が担当する。`sync_layout` 受信後に操作を有効にし、`press` にはPC側のボタンIDだけを送る。切断前の操作を再送しない。旧形式の `buttons` と現行の `pages` の両方を読み取る。QRには認証トークンが入るので、実機試験の記録には掲載しない。
