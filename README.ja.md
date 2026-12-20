<p align="center">
  <img src="Marks/Icon.png" width="112" height="112" alt="QuartzField">
</p>

<h1 align="center">QuartzField</h1>

<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center"><strong><a href="https://github.com/LaokeQwQ/QuartzField/releases/download/v0.2.0/QuartzField-0.2.0-arm64.dmg">DMG をダウンロード · Apple Silicon</a></strong> · <a href="https://github.com/LaokeQwQ/QuartzField/releases/download/v0.2.0/QuartzField-0.2.0-arm64.dmg.sha256">SHA-256</a> · <a href="https://github.com/LaokeQwQ/QuartzField/releases/latest">Latest</a></p>

『アークナイツ：エンドフィールド』中国本土向け PC 版を起動する非公式 macOS アプリです。[Hypergryph 公式版][hg] と [Bilibili 版][bili] を別々の Wine 環境で管理します。日本向けサーバーには対応していません。

**[Apple Silicon 版をダウンロード][release]** · [ビルド履歴][ci] · [メンテナンス][ops]

Apple Silicon 搭載 Mac と macOS 26 以降が必要です。QuartzField は SwiftUI と AppKit で動作します。Windows 版ゲームの実行には [FineWine 3.5.1][fw] と FEX を使い、[MoltenVK][mvk] が Vulkan を Metal に変換します。CrossOver は不要です。

**0.1.x からの更新**では[リリースページ][release]から一度だけ DMG を手動で取得してください。旧版の更新機能は ZIP のみに対応しています。アプリを置き換えてもゲームのインストール先は保持されます。

## 初回起動

1. arm64 用 DMG と対応する SHA-256 ファイルをダウンロードし、保存先で次のコマンドを実行します。検証後に DMG を開き、QuartzField.app を「アプリケーション」にドラッグしてください。配布版はアドホック署名で、Apple の公証は受けていません。

   ```sh
   shasum -a 256 -c QuartzField-*.dmg.sha256
   ```

2. 初期表示は英語です。**Settings → Appearance → Language** で「日本語」を選ぶと、QuartzField の表示言語だけが変わります。背景は「設定 → 外観 → 背景」で「静止画」に切り替えられます。ゲーム中は動画の再生が止まります。
3. 配信元を選択して「セットアップ」を押します。ランタイムとランチャーのダウンロードは約 345 MB です。ゲーム本体は別途必要です。インストール済みの場合は「ダウンロード → `Launcher.exe` を指定」で配信元のルートフォルダにあるファイルを選びます。
4. 配信元のランチャーでゲームをインストールまたは更新します。Vulkan を使う場合、DirectX 11 のチェックを外したまま「开始游戏」を押します。ログインは公式画面で行います。Bilibili 版では QR コードも使えます。

## 起動と修復

- 「ゲームを開始」は実行環境、ランチャー、ゲームのバージョンを検証します。自動検索は選択中の Wine ドライブ内に限定されます。外部にある場合は「Launcher.exe を指定」を使います。ホームのウインドウボタンで公式ランチャーだけを開けます。
- 自動起動には macOS のアクセシビリティと画面収録の許可が必要です。「設定 → 外観 → 権限を確認」から設定します。許可後に再確認や再起動が必要になる場合があります。検証済みのランチャー右下の開始ボタンを端末内で複数回確認し、一度だけ押します。ゲーム起動後にランチャーを隠します。画面ロック、権限不足、画面変更、更新時には手動で続けてください。画面を保存・送信しません。ロック解除後の動作確認は未完了です。
- 「ダウンロード → ゲームを修復」では公式アーカイブの最終分割ファイルを取得し、各ファイルのサイズと CRC32 を比較します。途中で中止できます。差異があれば「ランチャーを表示」から「游戏完整性检查」を実行します。修復は公式アプリで行います。ゲーム内更新分は比較対象に含まれない場合があります。
- GPU エラーで停止したらゲームとランチャーを終了し、「安定設定を使用」を選択します。同期送信、事前処理 4 スレッド、HUD オフに戻します。キャッシュの退避先は Recovery です。
- コンパクト HUD はシステムの GPU 使用率とゲームの常駐メモリを表示します。フレーム時間は Metal HUD で確認してください。ACE のモジュールとサービスの状態だけでは保護機能の正常動作は確認できません。

## グラフィックスとパフォーマンス

| 設定 | 使い方 |
| --- | --- |
| 互換性優先 | 初期設定です。同期送信を使い、高速演算を無効にします。黒い矩形が出る場合はまずこの設定を試してください。 |
| ドライバ標準 | 同期送信を使い、高速演算をシェーダーごとに制御します。 |
| 非同期送信 | 実験的な設定です。ドライバ標準からキューの送信方式だけを変更します。入力遅延とフレーム時間を比較してください。 |
| 描画スケール | 初期値は 100% です。GPU 負荷が高い場合は MetalFX と 85% または 75% を試せます。文字がぼやける場合があります。 |
| パイプライン事前処理 | 初期値は 6 スレッドです。記録済みのパイプラインを再利用します。新しいエフェクトではコンパイルが発生します。 |

設定を変更したらゲームとランチャーを終了して再起動します。初回ロード後に Metal HUD を有効にし、同じ解像度とフレームレート上限で同じルートを 60 秒間移動します。2 回目のフレーム時間と操作感を比較し、改善しない場合は元の設定に戻してください。キャッシュはローカルに保持されます。

## ダウンロードと検証

- 「ダウンロード → ゲームを取得」で差分またはフルパッケージのサイズを確認します。最大 6 個の curl プロセスが公式配信元から取得し、各ファイルのサイズと MD5 を確認します。中断後は配信情報を再取得して再開します。
- ファイルは QuartzField の `Downloads` に保存されます。インストールや結合、修復は公式プログラムが行います。再取得が必要な場合もあるため、二重ダウンロードを避けたい場合は公式ランチャーから直接インストールしてください。
- 通常は直接接続します。HTTP または SOCKS5H プロキシの設定は QuartzField にのみ適用されます。
- Cloudflare または GitHub から取得したポリシーの Ed25519 署名、ランタイムの 7 ファイル、ランチャーの 2 ファイルを検証します。通信障害時は検証済みのローカルポリシーを使えますが、公式サーバーへの接続が必要な処理もあります。[詳細][ops]
- ゲームのファイル一覧の検証値と 4 ファイルのヘッダーを確認します。登録されているビルドでは `Endfield.exe` の SHA-256 も確認します。全ファイルの検査と修復には公式ツールを使ってください。QuartzField の更新 DMG は GitHub の検証値と照合後、ディスクイメージを開いてアプリを置き換えます。

## 動作確認とプライバシー

以前のビルドで M1 Max 上の Bilibili 版 1.7.2 がゲーム内のフィールドまで進むことを確認しました。公式版はランチャーのゲーム選択画面まで確認済みです。公式版でのログインと新しい設定でのフレームレートは未検証です。一部の場面で黒い矩形、画面上端のちらつき、メニューを開く際の一時的な停止が報告されています。スワップチェーンの作成だけでは描画の正常性は判定できません。

QuartzField はゲームにコードを注入せず、プロセスメモリやゲームファイルの書き換え、ログイン認証の回避を行いません。**ACE の動作やアカウントの安全は保証できません。** プロジェクトへの自動テレメトリ送信はありません。アカウント情報とシェーダーキャッシュを収集しませんが、通常のリクエスト情報は接続先に届きます。ログ、一時 URL、Wine 環境を公開しないでください。

保存先は `~/Library/Application Support/QuartzField` です。公式版は `Prefixes/official`、Bilibili 版は `Prefixes/bilibili` を使い、`Runtimes` と `Policies` を共有します。公開 DMG にはゲーム素材、ランタイム、アカウント情報を含めていません。公式背景を取得できない場合は Metal で描画した山の風景を表示します。

## ビルド

```sh
swift test
node --test edge/test.mjs
./scripts/package.sh 0.2.0
```

パッケージの作成時にポリシーの署名を検証します。v から始まるタグをプッシュすると GitHub Actions がビルドとリリースの公開を行います。[署名とデプロイの手順][ops]

本プロジェクトは非公式です。ゲーム名、素材、商標は各権利者に帰属します。[FineWine][fw]、[MoltenVK][mvk]、[HG-Link][links]、[Hi3Helper][helper] の各プロジェクトに感謝します。

[release]: https://github.com/LaokeQwQ/QuartzField/releases
[ci]: https://github.com/LaokeQwQ/QuartzField/actions/workflows/release.yml
[hg]: https://endfield.hypergryph.com/
[bili]: https://www.biligame.com/detail/?id=108422
[fw]: https://github.com/stoicswe/FineWine/releases/tag/3.5.1
[mvk]: https://github.com/KhronosGroup/MoltenVK/blob/v1.4.2/Docs/MoltenVK_Configuration_Parameters.md
[ops]: docs/maintenance.md
[links]: https://github.com/ERSTT/HG-Link
[helper]: https://github.com/misaka10843/Hi3Helper.Plugin.Hypergryph
