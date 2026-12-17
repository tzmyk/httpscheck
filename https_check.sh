#!/bin/bash
#
# https_check.sh
#   指定 URL へ HTTPS 接続できるかを確認する。
#   - 接続できた     → NG（ログに独自メッセージを書き込み、終了コード 1）
#   - 接続できなかった → OK（終了コード 0）
#
#   cron 例（5 分ごと）:
#     */5 * * * * /usr/local/bin/https_check.sh >/dev/null 2>&1
#

# ===== 設定（ここを書き換える） =====================================
# 接続確認に使う URL
TARGET_URL="https://www.example.com/"

# 書き込み先ログ
#   "syslog" を指定すると logger 経由で syslog に書き込む（RHEL 系なら /var/log/messages に出力される）
#   ファイルパスを指定するとそのファイルに直接追記する
LOG_DEST="syslog"

# syslog に書き込む際のタグ（/var/log/messages で grep しやすい名前にする）
LOG_TAG="https_check"

# 接続タイムアウト（秒）/ 全体タイムアウト（秒）
CONNECT_TIMEOUT=10
MAX_TIME=20

# OK の場合もログに残すか（1: 残す / 0: 残さない）
LOG_ON_OK=0
# ====================================================================

PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

write_log() {
    local level="$1"
    local msg="$2"

    if [ "$LOG_DEST" = "syslog" ]; then
        logger -t "$LOG_TAG" -p "user.${level}" -- "$msg"
    else
        printf '%s %s %s: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$(hostname -s)" "$LOG_TAG" "$msg" >> "$LOG_DEST"
    fi
}

# -k: 証明書エラーでも「接続できた」と判定するため検証をスキップ
# -o /dev/null: 本文は不要
# HTTP ステータスが 4xx/5xx でもサーバまで到達していれば curl は 0 を返す（= 接続できた）
http_code=$(curl -k -s -o /dev/null \
    --connect-timeout "$CONNECT_TIMEOUT" \
    --max-time "$MAX_TIME" \
    -w '%{http_code}' \
    "$TARGET_URL")
rc=$?

if [ "$rc" -eq 0 ]; then
    # 接続できた → NG
    write_log "warning" "NG: HTTPS connection to ${TARGET_URL} succeeded (http_code=${http_code}). This connection should be blocked."
    exit 1
else
    # 接続できなかった → OK
    if [ "$LOG_ON_OK" -eq 1 ]; then
        write_log "info" "OK: HTTPS connection to ${TARGET_URL} failed as expected (curl_rc=${rc})."
    fi
    exit 0
fi
