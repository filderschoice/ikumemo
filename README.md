# いくメモ（Ikumemo）

話しかけるだけで買い物メモ。買ったらスワイプで記録。後からカレンダーで振り返れる Android アプリです。

> 買い物に「**いく**」ときの、いちばん身近な「**メモ**」。
> いく前に話して残す。買ったらスワイプで記録。その記録が、次にいくときの「いつもの」になる。

- アカウント登録なし・サーバーなし・広告なし・解析ツールなし。データはすべて端末の中に保存します
- 家計簿（金額の記録）と、家族などとの共有は行いません。「何を・いつ・どこで買ったか」と
  「使い切り忘れ防止」に集中します

## 開発の状況

アプリの機能（メモ・音声入力・カレンダー・お知らせ・着せ替え・ウィジェット・初めての案内と使い方）は実装済みです。
リポジトリは公開済みで、ご意見フォームでご意見・ご要望を受け付けています。
現在は Google Play のクローズドテスト中で、製品版はまだ公開していません。参加の案内は [docs/CLOSED_TEST.md](docs/CLOSED_TEST.md) を参照してください。
紹介ページ: <https://filderschoice.github.io/ikumemo/>

要件と判断の背景は [PLAN.md](PLAN.md)、今後のタスクは
[docs/records/managed/BACKLOG.md](docs/records/managed/BACKLOG.md) を参照してください。

## 前提環境

- JDK 17
- Android SDK（compileSdk / targetSdk 36、build-tools 36.0.0）
- Gradle 8.13（リポジトリ同梱の Gradle Wrapper を使うため、別途インストールは不要）
- Markdown の静的解析と記録ファイルの検証には Node.js（`npx`）と Python 3 + PyYAML を使います

Android SDK の場所は環境変数 `ANDROID_HOME`、または `local.properties`（`.gitignore` 対象）の
`sdk.dir` で指定します。

## ビルド・実行・テスト

Gradle Wrapper 経由で、すべてリポジトリのルートから実行します（Windows では `gradlew.bat`）。

```bash
# コードスタイル（ktlint）。違反は ./gradlew ktlintFormat で自動修正できる
./gradlew ktlintCheck

# 静的解析（detekt）と Android Lint
./gradlew detekt lintDebug

# 単体テスト（core / mobile 全モジュール）
./gradlew testDebugUnitTest :core:test

# 時間のかかるテスト（2 万件の検索性能など）も含めて流す
./gradlew testDebugUnitTest -PslowTests

# スクリーンショットテストの確認（画面ごとに流す。例はメモ画面。calendar・reminder も同様）
./gradlew :mobile:testDebugUnitTest -PslowTests -Proborazzi.test.verify=true --tests "*MainScreensScreenshotTest.memo*"

# デバッグ版 APK のビルド
./gradlew assembleDebug

# 接続した端末へデバッグ版を入れる
./gradlew :mobile:installDebug
```

デバッグ版は applicationId が `com.ikumemo.mobile.debug`、アプリ名が「いくメモ（debug）」になり、
Google Play 版と同じ端末に並べて入れられます。

品質ゲート（コミット・プルリクエスト前に成功を確認するコマンドと合否基準）の正本は
[CLAUDE.md](CLAUDE.md)「本リポジトリの品質ゲート定義」です。本リポジトリに CI はありません。

## リリースビルド

Google Play へ提出する署名付きビルドの署名情報は、作業フォルダの外の
`%USERPROFILE%\.secrets\android\ikumemo.xml` に暗号化して保存します。初回に一度だけ、PowerShell 7（`pwsh`）で登録します。

```powershell
pwsh -NoProfile -File scripts/register-signing-secrets.ps1
```

- `local.properties` に `RELEASE_STORE_FILE` / `RELEASE_STORE_PASSWORD` / `RELEASE_KEY_ALIAS` /
  `RELEASE_KEY_PASSWORD` があれば取り込み、無い項目は入力を求めます（入力は画面に表示しません）。
  `RELEASE_STORE_FILE` は鍵ストアの絶対パスにします。上書きは `-Force` を付けます。
- 暗号化は Windows の DPAPI で、復号できるのは同じ PC の同じユーザーだけです（同じユーザーで動くプログラムは
  復号できます）。PC の再セットアップに備え、鍵ストアと 2 つのパスワードの原本はパスワードマネージャーにも保管します。
- 署名付きビルドを確認したら、`local.properties` の上記 4 項目を削除します（`sdk.dir` は残します。
  登録スクリプトは `local.properties` を変えません）。
- `scripts\release-build.bat` は、登録した値を Gradle の実行中だけ環境変数
  `ORG_GRADLE_PROJECT_RELEASE_*` で渡します。どちらにも署名情報が無いときは失敗します。

アップロード鍵は手元の PC だけに置き、リポジトリや GitHub へは渡しません（Play App Signing を使います）。
署名情報が無くても `assembleDebug` 等の通常のビルドには影響しません。`./gradlew :mobile:bundleRelease` を直接
実行した場合は暗号化ファイルを読まないため、`local.properties` に値が無ければ署名なしになります。

`versionCode` / `versionName` の管理を含めたリリースビルドは、次のバッチファイルで行います。
現在のバージョンは `scripts/version.properties` に記録され、ビルドが成功したときだけ更新されます。

```bat
rem versionCode を 1 増やしてビルドする（versionName はそのまま）
scripts\release-build.bat

rem versionCode / versionName を指定してビルドする（増やさない）
scripts\release-build.bat -VersionCode 10 -VersionName 1.0.0
```

成果物は `mobile/build/outputs/bundle/release/mobile-release.aab` です。Play Console へ手動で
アップロードします（内部テスト → クローズドテスト → 製品版）。Play への自動アップロードは行いません。
署名した証明書は次のコマンドで確かめます（AAB は `apksigner` ではなく `keytool` を使います）。

```powershell
keytool -printcert -jarfile mobile/build/outputs/bundle/release/mobile-release.aab
```

## プロジェクト構成

| パス | 内容 |
| --- | --- |
| `core/` | Android に依存しない純 Kotlin/JVM のロジック（`com.ikumemo.core`）。JVM の単体テストだけで検証する |
| `mobile/` | Android アプリ本体（`com.ikumemo.mobile`）。画面・データ層・ウィジェット |
| `mobile/src/main/kotlin/com/ikumemo/mobile/` | 画面ごとのパッケージ。`shoppinglist/`（メモ）・`calendar/`・`reminder/`（お知らせ）・`voice/`（音声入力）・`widget/`・`settings/`・`guide/`（初めての案内とその場のガイド）・`help/`（使い方）・`data/`（保存） |
| `mobile/src/main/kotlin/com/ikumemo/mobile/designsystem/` | テーマ 4 種（ポップ／やさしい／クール／シンプル）、配色、文字の大きさ |
| `mobile/src/main/assets/help/` | アプリ内の使い方の正本（Markdown）。`docs/USER_GUIDE.md` の元 |
| `mobile/screenshots/` | スクリーンショットテスト（Roborazzi）の正解画像 |
| `mobile/src/release/generated/baselineProfiles/` | 生成した Baseline Profile（起動の高速化） |
| `baselineprofile/` | Baseline Profile を作るモジュール（手順は `docs/BASELINE_PROFILE.md`） |
| `site/` | 紹介ページ（GitHub Pages）とご意見フォームへの転送ページ（`site/README.md`） |
| `config/detekt/` | detekt の設定 |
| `scripts/` | バージョン管理・リリースビルド・品質ゲートの一括実行・秘密情報のスキャン・記録ファイルの検証・使い方の Web 版の生成・UI デザイン設計書の生成・ストア用と紹介ページ用のスクリーンショットの加工・git のフック（`git push` などを止める） |
| `docs/records/` | 設計書・実施記録・未対応事項（AI エージェントが更新する記録ファイル） |
| `rules/` | AI エージェントのガードレール |

## 関連ドキュメント

- [PLAN.md](PLAN.md): 開発開始前の計画書（要件と判断の背景。開発開始後は更新しない）
- [docs/design/WIREFRAME.md](docs/design/WIREFRAME.md): 主要な画面とシートのワイヤーフレーム
- [docs/design/UI_DESIGN.html](docs/design/UI_DESIGN.html): 実装の現状を 1 枚にまとめた UI デザイン設計書
- [docs/records/managed/DESIGN.md](docs/records/managed/DESIGN.md): 実装済み内容の統合設計書
- [docs/records/managed/BACKLOG.md](docs/records/managed/BACKLOG.md): 未対応事項・課題・次ステップ
- [CONTRIBUTING.local.md](CONTRIBUTING.local.md): 報告の受け付け方針（Issue は受付、外部の Pull Request は非受付）と
  本リポジトリ固有の開発プロセス（共通規約は [CONTRIBUTING.md](CONTRIBUTING.md)）
- [SECURITY.md](SECURITY.md): 脆弱性の報告方法
- [site/README.md](site/README.md): 紹介ページと転送ページの構成・公開の手順
- [docs/BASELINE_PROFILE.md](docs/BASELINE_PROFILE.md): Baseline Profile の作り方
- [docs/USER_GUIDE.md](docs/USER_GUIDE.md): 使い方（アプリ内の使い方 `mobile/src/main/assets/help/` から
  `scripts/make-user-guide.py` で作る）
- [docs/SUPPORT.md](docs/SUPPORT.md): よくある質問・ご意見の送り方（利用者向け）
- [docs/RELEASE_NOTES.md](docs/RELEASE_NOTES.md): バージョンごとの変更点（利用者向け）
- [docs/CLOSED_TEST.md](docs/CLOSED_TEST.md): クローズドテスト参加の案内
- [docs/FEEDBACK.md](docs/FEEDBACK.md): ご意見の受け付けと運用の手順（オーナー向け）
- [docs/store/PRIVACY_POLICY.md](docs/store/PRIVACY_POLICY.md) / [docs/store/STORE_LISTING.md](docs/store/STORE_LISTING.md):
  プライバシーポリシー（公開版）とストア掲載文の正本
- [docs/store/images/](docs/store/images/): ストア掲載用の画像（`icon-512.png`・`feature-graphic.png` はテスト `StoreIconExportTest`・
  `StoreFeatureGraphicExportTest` で書き出す。手順は STORE_LISTING.md）
- [CHANGELOG.md](CHANGELOG.md): リポジトリの運用ルール・ドキュメントの変更履歴
- [CLAUDE.md](CLAUDE.md) / [.github/copilot-instructions.md](.github/copilot-instructions.md): AI エージェントの実行ルール

## ライセンス

[Apache License 2.0](LICENSE)。著作権表示は [NOTICE](NOTICE) を参照してください。
