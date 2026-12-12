# Shiftize 開発ドキュメント

Shiftizeプロジェクトで開発・レビューを行う際の共通ガイド。

---

## 開発方針

- **Supabase最適化**: データ取得量とクエリ回数を抑える
- **ユーザビリティ**: 管理者・一般ユーザー双方の操作性を維持・改善する
- **セキュリティ**: RLS、入力検証、店舗単位のデータ分離を維持する
- **コード品質**: TypeScript strictモードを守り、新しい `any` を追加しない
- **変更範囲**: 1つのPRでは目的を1つに絞る

---

## プロジェクト概要

Expo / React Native WebとSupabaseで構築されたシフト管理アプリ。Expo RouterによるWeb・モバイル共通の画面構成を採用している。

### 技術スタック

```text
React 19 + React Native 0.81 + Expo SDK 54 + Expo Router 6
TypeScript 5.9（strictモード）
Supabase（PostgreSQL、Auth、Realtime）
Zod 4.6（入力検証）+ CryptoJS（暗号化）
```

### 主要機能

- メールアドレスまたは店舗ID・ユーザー名によるログイン
- 管理者（`master`）と一般ユーザー（`user`）の権限制御
- シフトの作成、編集、一覧表示、提出、確認
- 月別ガントチャートの表示・編集
- ユーザー管理とパスワード変更
- 給与計算と印刷・PDF出力
- Supabase Realtimeによるシフト更新の同期
- 店舗単位の設定、時間区分、監査ログ
- Web/PWA対応

Google Calendar連携、募集シフトのQR/URL共有、業務・タスク自動配置、他店舗連携は2026年7月の整理で削除済み。

---

## アーキテクチャ

### 画面構成

```text
src/app/
├── (auth)/              # ログイン
└── (main)/
    ├── master/          # 管理者画面
    └── user/            # 一般ユーザー画面
```

ルートレイアウトでサービス、テーマ、認証、ルートガードを初期化する。ロール別レイアウトでも権限を確認し、異なるロールの画面へ遷移した場合は適切なホームへ戻す。

### Service Locatorパターン

```text
ServiceProvider（シングルトン、9サービス）
├── auth                 → SupabaseAuthAdapter
├── users                → SupabaseUserAdapter
├── shifts               → SupabaseShiftAdapter
├── stores               → SupabaseStoreAdapter
├── settings             → SupabaseSettingsAdapter
├── audit                → SupabaseAuditAdapter
├── shiftConfirmations   → SupabaseShiftConfirmationAdapter
├── teacherStatus        → SupabaseTeacherStatusAdapter
└── shiftSubmissions     → SupabaseShiftSubmissionAdapter
```

- UIからのデータ操作は原則として`ServiceProvider`経由で行う
- Adapter層でDBの`snake_case`とTypeScriptの`camelCase`を変換する
- Supabaseクライアントの直接利用は認証状態監視など、サービス層では代替しにくい処理に限定する
- Realtimeフィルターへ値を渡す前に店舗IDを検証する

### ディレクトリ構成

```text
src/
├── app/          # Expo Routerのルート
├── common/       # 定数、Context、モデル、UI、ユーティリティ
├── modules/      # home、master、login、user、再利用ウィジェット
└── services/     # インターフェース、Supabase Adapter、認証

supabase/
└── migrations/   # DBスキーマ、RPC、RLSポリシー

public/           # Web/PWAの静的ファイル
assets/           # 画像、アイコン、フォント
```

### パスエイリアス

```text
@/*          → ./src/*
@components/ → src/common/common-ui/*
@utils/      → src/common/common-utils/*
@types/      → src/common/common-models/*
@services/   → ./src/services/*
@features/   → ./src/modules/*
```

---

## 環境変数

必要な環境変数は`.env.example`を参照する。

```env
EXPO_PUBLIC_SUPABASE_URL=
EXPO_PUBLIC_SUPABASE_ANON_KEY=
```

- `EXPO_PUBLIC_`で始まる値はクライアントへ公開される
- Service Role Keyなどの秘密情報をクライアント側へ置かない
- 実際の値を含む`.env`をコミットしない

---

## コマンド

```bash
# 依存関係
npm ci

# 開発
npm run dev
npm run web

# PR前の品質確認
npx expo-doctor
npx tsc --noEmit
npm run lint
npm run build
npm audit --omit=dev

# Webビルド
npm run build
npm run vercel-build

# バンドル分析
npm run analyze:bundle
```

`npm audit fix --force`はExpo SDKやReact Nativeを互換範囲外へ更新する可能性があるため、差分を確認せず実行しない。

---

## テスト

2026年7月の学習用整理でJest設定と既存テストは削除されており、現在は自動テストがない。

変更時は少なくともExpo Doctor、型チェック、Lint、Webビルドを実行する。認証、権限制御、シフトCRUDを変更する場合は、管理者と一般ユーザー双方の手動確認も行う。

テストを再導入する場合は、Supabaseクライアントをモックし、サービス層と重要なビジネスロジックから優先して追加する。

---

## セキュリティ

### 実装済みの主な対策

| 対策 | 実装箇所 |
| --- | --- |
| 暗号化 | `common-utils/security/encryptionUtils.ts` |
| 店舗単位のRLS | `supabase/migrations/` |
| タイミング攻撃対策 | `safeStringCompare()` |
| Realtimeフィルター検証 | `validateStoreId()` |
| 管理者の店舗ID確認 | `SupabaseUserAdapter` |
| CSRFトークン管理 | `CSRFTokenManager` |
| ログイン試行制限 | `RateLimiter` |
| 入力検証 | Zodスキーマ、入力サニタイズ |
| 監査ログ | `SupabaseAuditAdapter` |

### 守るべきルール

- RLSでは必ずユーザーと`store_id`の関係を検証する
- 管理者操作でも対象データの店舗IDを確認する
- 必要な列だけを取得し、安易に`select("*")`を追加しない
- ユーザー入力をRealtimeフィルターやクエリへ渡す前に検証する
- 認証エラーで内部情報やユーザーの存在有無を漏らさない
- シークレットや個人情報をログへ出力しない

---

## パフォーマンス

- 大きな一覧では`FlatList`などの仮想化を使う
- 頻繁に再描画される箇所では`React.memo`、`useMemo`、`useCallback`を検討する
- ループ内の`Array.find()`を避け、必要に応じて`Map`を使う
- タイマー、購読、Realtimeチャンネルは必ずクリーンアップする
- Supabaseでは必要列だけを取得する
- パフォーマンス最適化は計測または明確なボトルネックに基づいて行う

---

## バージョン管理

- セマンティックバージョニングを使用する
- アプリバージョンは`package.json`を基準とする
- Expo関連パッケージは`npx expo install`と`npx expo-doctor`で互換性を確認する
- 依存更新ではメジャー更新と互換パッチ更新を同じPRへ混在させない

### コミット規約

```text
feat: 新機能
fix: バグ修正
perf: パフォーマンス改善
refactor: 挙動を変えない構造改善
test: テスト追加・修正
docs: ドキュメント
chore: 依存関係や設定などの保守
```

ブランチ名には`feat/`、`fix/`、`refactor/`、`perf/`、`test/`、`docs/`、`chore/`を使用する。

---

## 現在の留意事項

- 自動テストは未導入
- 残っているnpm audit警告の多くはExpo / React Nativeの推移依存で、解消にはSDK更新の検討が必要
- Supabaseマイグレーション`008_remove_unused_features.sql`は削除済み機能のDBオブジェクトを除去する
- Web公開環境の設定はホスティングサービス側でも管理されるため、変更時はBuild CommandとPublish Directory（`dist`）を確認する
