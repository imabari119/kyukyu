#!/usr/bin/env bash
set -euo pipefail

# -------------------------
# 使い方
#   ./toban_curl.sh        受付日の min ～ max をすべて取得
#   ./toban_curl.sh 10     最大 10 日分だけ取得
# -------------------------
LIMIT_DAYS="${1:-}"

BASE="https://www.iryou.teikyouseido.mhlw.go.jp/znk-web/juminkanja"
DIR="./output"
COOKIE="cookie.txt"
mkdir -p "$DIR"
rm -f "$COOKIE"

echo "[INFO] Cookie 初期化中..."
curl -sSL -c "$COOKIE" "$BASE/S2310/initialize?pref=38" -o /dev/null

echo "[INFO] CSRF トークン取得中..."
C=$(curl -sSL -b "$COOKIE" -c "$COOKIE" "$BASE/S2700/initialize" \
  | grep -oP 'name="_csrf" value="\K[^"]+' | head -1 || true)

if [[ -z "$C" ]]; then
  echo "[ERROR] CSRF トークン取得失敗"
  exit 1
fi

echo "[INFO] 検索実行..."
curl -sSL -b "$COOKIE" -c "$COOKIE" \
  -d "_csrf=$C" \
  -d "_kyukyuNijiIryknCd=on" \
  -d "_shikuchosonCd=on" \
  -d "shikuchosonCd=202" \
  "$BASE/S2700/search" \
  -o first.html

sleep 1

# -------------------------
# 日付入力欄の min / max を取得
# -------------------------
MIN=$(grep -oP 'id="specifyDate"[^>]*\smin="\K[^"]+' first.html | head -1 || true)
MAX=$(grep -oP 'id="specifyDate"[^>]*\smax="\K[^"]+' first.html | head -1 || true)

if [[ -z "$MIN" || -z "$MAX" ]]; then
  echo "[WARN] min/max を取得できなかったので 今日 ～ 30日後 にします"
  MIN=$(date +%F)
  MAX=$(date -d "+30 days" +%F)
fi

# 日数の上限が指定されていれば、その範囲に絞る
if [[ -n "$LIMIT_DAYS" ]]; then
  LIMIT_END=$(date -d "$MIN +$((LIMIT_DAYS - 1)) days" +%F)
  if [[ "$LIMIT_END" < "$MAX" ]]; then
    MAX="$LIMIT_END"
  fi
fi

echo "[INFO] 対象期間: $MIN ～ $MAX"

# -------------------------
# 日付ごとに取得
# -------------------------
cur="$MIN"
while [[ ! "$cur" > "$MAX" ]]; do
  ymd="${cur//-/}"
  url="$BASE/S2720/search?specifyDate=${cur}&selectDate=${cur}&searchDate=${MIN}"

  echo "[INFO] 取得中: $cur → ${DIR}/${ymd}.html"
  curl -sSL -b "$COOKIE" "$url" \
    | hxclean | hxnormalize -x | hxselect 'div.resultList' > "${DIR}/${ymd}.html" || true

  if [[ ! -s "${DIR}/${ymd}.html" ]]; then
    echo "[WARN] ${cur} は resultList が空でした（検索条件が無効の可能性）"
  fi

  cur=$(date -d "$cur +1 day" +%F)
  sleep 1
done

echo "[INFO] 完了しました。"
