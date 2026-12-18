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
CITY="202"
TODAY=$(date +%F)

mkdir -p "$DIR"
rm -f "$COOKIE"

echo "[INFO] Cookie 初期化中..."
curl -sSL -c "$COOKIE" "$BASE/S2310/initialize?pref=38" -o /dev/null

echo "[INFO] 地域選択画面を開く..."
curl -sSL -b "$COOKIE" -c "$COOKIE" "$BASE/S2700/initialize" -o /dev/null

# -------------------------
# 検索条件（市区町村）をセッションに保存する AJAX GET
# -------------------------
echo "[INFO] 検索条件を設定中（市区町村コード: $CITY）..."
curl -sS -G -b "$COOKIE" -c "$COOKIE" \
  -H "Accept: application/json, text/javascript, */*; q=0.01" \
  -H "Content-Type: application/json" \
  -H "ajaxFlag: true" \
  -H "X-Requested-With: XMLHttpRequest" \
  -e "$BASE/S2700/initialize" \
  --data-urlencode "shikuchosonCd[]=$CITY" \
  --data-urlencode "date=$TODAY" \
  "$BASE/S2700/search" \
  -o ajax.json

echo "[INFO] AJAX 応答: $(head -c 200 ajax.json)"
sleep 1

# -------------------------
# 当番医一覧を開き、日付入力欄の min / max を取得
# -------------------------
curl -sSL -b "$COOKIE" -c "$COOKIE" \
  -e "$BASE/S2700/initialize" \
  "$BASE/S2720/initialize" -o first.html

MIN=$(grep -oP 'id="specifyDate"[^>]*\smin="\K[^"]+' first.html | head -1 || true)
MAX=$(grep -oP 'id="specifyDate"[^>]*\smax="\K[^"]+' first.html | head -1 || true)

if [[ -z "$MIN" || -z "$MAX" ]]; then
  echo "[WARN] min/max を取得できなかったので 今日 ～ 30日後 にします"
  MIN="$TODAY"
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
# 日付ごとに取得（GET のみ）
# -------------------------
cur="$MIN"
while [[ ! "$cur" > "$MAX" ]]; do
  ymd="${cur//-/}"
  url="$BASE/S2720/search?specifyDate=${cur}&selectDate=${cur}&searchDate=${MIN}"

  echo "[INFO] 取得中: $cur → ${DIR}/${ymd}.html"
  curl -sSL -b "$COOKIE" -e "$BASE/S2720/initialize" "$url" \
    | hxclean | hxnormalize -x | hxselect 'div.resultList' > "${DIR}/${ymd}.html" || true

  if [[ ! -s "${DIR}/${ymd}.html" ]]; then
    echo "[WARN] ${cur} は resultList が空でした（検索条件が無効の可能性）"
  fi

  cur=$(date -d "$cur +1 day" +%F)
  sleep 1
done

echo "[INFO] 完了しました。"
