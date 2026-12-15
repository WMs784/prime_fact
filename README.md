# 素因数分解計算機 / Prime Factorization Calculator

正の整数を入力すると素因数分解の結果を表示する Flutter アプリです。日本語・英語に対応しています。

A Flutter app that factorizes a positive integer into primes. Supports Japanese and English.

---

# ユーザー向け / For Users

## 機能 / Features

- 30 桁以下の正の整数を素因数分解
- `2*3+4^4` のような式 (`+ - * ^ ( )`) を入力すると、計算した値を素因数分解
- 入力が素数の場合はその旨を表示
- 計算履歴の保存・表示
- 日本語 / 英語 (端末の言語設定に従う)

## インストール / Install

- Android: [Google Play](https://play.google.com/store/apps/details?id=project.My_prime_nember)
- 動作環境: Android 7.0 (API 24) 以上

## 使い方 / Usage

1. 入力欄に 30 桁以下の正の整数か式を入力する (演算子は入力欄の下のボタンでも入力できる)
2. 「calculate」ボタンを押す
3. 素因数分解の結果 (素数の場合はその旨) が表示される
4. 過去の計算はドロワーの「履歴」から確認できる

## サポート / Support

- [アプリ紹介・プライバシーポリシー](https://wms784.github.io/prime_fact/)
- 不具合報告・問い合わせ: アプリのドロワー内「お問い合わせ」、または GitHub Issues

## ライセンス / License

[MIT License](LICENSE) の下で公開しています。

This project is licensed under the [MIT License](LICENSE).

---

# コミッター向け / For Contributors

## 必要環境

- Flutter 3.50 以上 (Dart 3.14 以上)
- Android: AGP 9.1 / Gradle 9.3 (ラッパーに同梱)。古い Flutter ではビルドできません

## セットアップ

```bash
git clone https://github.com/WMs784/prime_fact.git
cd prime_fact
flutter pub get
git config core.hooksPath .githooks   # pre-commit フックを有効化 (初回のみ)
```

pre-commit フックはコミット前に、書式 (`dart format`)、`flutter analyze`、依存の向き、複雑度、`flutter test` を検査します。
依存の向きには `lakos`、複雑度には `lizard` が必要で、入っていなければその検査は飛ばします (CI では必ず検査します)。

```bash
dart pub global activate lakos 2.0.7
pip install lizard==1.26.0
```

## 開発コマンド

```bash
flutter run            # 実機・エミュレータで起動
flutter analyze        # 静的解析
flutter test           # テスト
flutter gen-l10n       # ARB 変更後にローカライズを再生成
```

## ビルド

```bash
flutter build apk          # Android APK
flutter build appbundle    # Android App Bundle (Play Store 向け)
flutter build ios
```

Release ビルドの署名には `android/key.properties` が必要です (リポジトリには含まれません)。

## ディレクトリ構成

| パス | 内容 |
| --- | --- |
| `lib/main.dart` | アプリのエントリポイント |
| `lib/app/` | ホーム画面・ドロワー・設定 |
| `lib/calculator/judge.dart` | 素数判定 (Miller-Rabin) と素因数分解 (Pollard-Brent) |
| `lib/daily/` | 今日の素因数分解 |
| `lib/history/history_*.dart` | 計算履歴 (`shared_preferences` で永続化) |
| `lib/l10n/` | 日英のローカライズ (ARB) |
| `test/` | テスト |

## ブランチ運用と CI

- `master` から feature ブランチを切り、`master` 向けに PR を作成します
- GitHub Actions (`.github/workflows/ci.yml`) が PR と `master` への push で、書式・静的解析・複雑度・テスト・依存の向き・CI のファイルの lint と、debug APK のビルドを検査します。Web のビルドは PR で検査します
- 変更した行の 90% 以上をテストで通す必要があります (Codecov)
- 検査の詳細は [CLAUDE.md](CLAUDE.md) にあります
- 自動生成される各プラットフォームのプラグイン登録ファイル (`generated_plugin_registrant.*` など) は Git 管理対象外です
