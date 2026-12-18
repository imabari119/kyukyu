#!/usr/bin/env bash
set -euo pipefail

# -------------------------
# 取得日数（デフォルト 10）
# -------------------------
DAYS="${1:-10}"

BASE="https://www.iryou.teikyouseido.mhlw.go.jp/znk-web/juminkanja"
DIR="./output"
COOKIE="cookie.txt"
CITY="202"

TODAY=$(date +%F)
TODAY_YMD=$(date +%Y%m%d)

mkdir -p "$DIR"

# 依存コマンドの確認（hxclean / hxnormalize / hxselect を使う場合）
for cmd in curl hxclean hxnormalize hxselect; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "[ERROR] 必要なコマンドが見つかりません: $cmd" >&2
    exit 1
  fi
done

echo "[INFO] Cookie 初期化中..."
curl -sSL -c "$COOKIE" \
  "$BASE/S2310/initialize?pref=38" \
  -o /dev/null

curl -sSL -b "$COOKIE" -c "$COOKIE" \
  "$BASE/S2700/initialize" \
  -o /dev/null

echo "[INFO] 検索実行中（市区町村: ${CITY}, 基準日: ${TODAY}）..."
curl -sS -G -b "$COOKIE" -c "$COOKIE" \
  -H "Accept: application/json, text/javascript, */*; q=0.01" \
  -H "Content-Type: application/json" \
  -H "ajaxFlag: true" \
  -H "X-Requested-With: XMLHttpRequest" \
  -e "$BASE/S2700/initialize" \
  --data-urlencode "shikuchosonCd[]=$CITY" \
  --data-urlencode "date=$TODAY" \
  "$BASE/S2700/search" \
  -o /dev/null

# 初期一覧（当日分）を取得して抽出
echo "[INFO] 取得中: ${TODAY_YMD} → ${DIR}/${TODAY_YMD}.html"
curl -sSL -b "$COOKIE" -c "$COOKIE" \
  -e "$BASE/S2700/initialize" \
  "$BASE/S2720/initialize" \
  | hxclean | hxnormalize -x | hxselect -s '\n' 'div.resultList' \
  > "${DIR}/${TODAY_YMD}.html"

sleep 1

# -------------------------
# 翌日〜DAYS日分ループ
# -------------------------
echo "[INFO] データ取得開始...（${DAYS}日分）"

for i in $(seq 1 "$DAYS"); do
  target_date=$(date -d "+${i} day" +%F)
  ymd=$(date -d "+${i} day" +%Y%m%d)

  url="${BASE}/S2720/search?specifyDate=${target_date}&selectDate=${target_date}&searchDate=${TODAY}"

  echo "[INFO] 取得中: ${ymd} → ${DIR}/${ymd}.html"
  curl -sSL -b "$COOKIE" -c "$COOKIE" \
    -e "$BASE/S2720/initialize" \
    "$url" \
    | hxclean | hxnormalize -x | hxselect -s '\n' 'div.resultList' \
    > "${DIR}/${ymd}.html"

  sleep 1
done

echo "[INFO] 完了しました。"
