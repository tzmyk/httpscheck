# https_check.sh

指定したサーバへ HTTPS 接続できるかを確認するシェルスクリプトです。
「本来遮断されているべき通信が、実際に遮断されているか」を cron で定期的に確認する用途を想定しています。

| 結果 | 判定 | 終了コード | ログ出力 |
|---|---|---|---|
| 接続できた | **NG** | 1 | あり（warning） |
| 接続できなかった | **OK** | 0 | なし（`LOG_ON_OK=1` のときだけ info で出力） |

## 動作要件

- bash
- curl
- logger（util-linux。`LOG_DEST="syslog"` のとき使用）

## 設定

スクリプト冒頭の変数を書き換えて設定します。

| 変数 | 既定値 | 説明 |
|---|---|---|
| `TARGET_URL` | `https://www.example.com/` | 接続確認に使う URL |
| `LOG_DEST` | `syslog` | ログの書き込み先。`syslog` なら logger 経由で syslog に書き込み（RHEL 系では `/var/log/messages` に出力）、ファイルパスを指定するとそのファイルに直接追記 |
| `LOG_TAG` | `https_check` | ログに付けるタグ。grep で検索するときの目印 |
| `CONNECT_TIMEOUT` | `10` | 接続タイムアウト（秒） |
| `MAX_TIME` | `20` | 処理全体のタイムアウト（秒） |
| `LOG_ON_OK` | `0` | `1` にすると OK のときもログを残す |

## 判定ロジック

curl の終了コードで判定します。

- **終了コード 0 → 接続できた（NG）**
  - HTTP ステータスが 4xx/5xx でも、サーバまで到達しているので NG と判定します。
  - 証明書エラー（自己署名証明書・期限切れなど）でも NG と判定されるよう、`-k` で証明書の検証をスキップしています。
- **終了コード 0 以外 → 接続できなかった（OK）**
  - 主な例: 6（名前解決できない）、7（接続拒否）、28（タイムアウト）、35（TLS ハンドシェイクの失敗）

## 設置

```bash
sudo install -m 755 https_check.sh /usr/local/bin/https_check.sh
sudo vi /usr/local/bin/https_check.sh   # TARGET_URL などを設定
```

手動実行で動作を確認します。

```bash
/usr/local/bin/https_check.sh; echo "rc=$?"
```

## cron 設定例

5 分ごとに実行する場合:

```
*/5 * * * * /usr/local/bin/https_check.sh >/dev/null 2>&1
```

`LOG_DEST` にファイルパスを指定し、そのファイルへの書き込みに root 権限が必要な場合は、root の crontab（`sudo crontab -e`）か `/etc/cron.d/` に設定してください。

## ログ出力例

`LOG_DEST="syslog"`（`/var/log/messages`）の場合:

```
Dec 17 09:00:01 host01 https_check[12345]: NG: HTTPS connection to https://www.example.com/ succeeded (http_code=200). This connection should be blocked.
```

ファイル出力の場合:

```
2026-12-17 09:00:01 host01 https_check: NG: HTTPS connection to https://www.example.com/ succeeded (http_code=200). This connection should be blocked.
2026-12-17 09:05:03 host01 https_check: OK: HTTPS connection to https://www.example.com/ failed as expected (curl_rc=28).
```

NG を検索する:

```bash
grep 'https_check.*NG' /var/log/messages
```

## 注意事項

- `/var/log/messages` に直接追記するより、`LOG_DEST="syslog"` の利用を推奨します。rsyslog による書き込みと競合せず、root 権限も不要です。
- HTTP プロキシ経由の環境では、`https_proxy` などの環境変数が cron 実行時に設定されていないことがあります。手動実行と cron 実行で結果が違う場合は、プロキシ設定の有無を確認してください。
