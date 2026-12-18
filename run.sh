#!/usr/bin/env bash
set -euo pipefail

# -------------------------
# 使い方
#   ./toban_curl.sh        今日から 30 日後まで取得
#   ./toban_curl.sh 10     今日から 10 日後まで取得
# -------------------------
DAYS="${1:-30}"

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

# 当番医一覧を開く（ブラウザと同じ遷移）
curl -sSL -b "$COOKIE" -c "$COOKIE" \
  -e "$BASE/S2700/initialize" \
  "$BASE/S2720/initialize" -o first.html

# -------------------------
# 1日分を取得して out に保存。resultList が空なら失敗(1)を返す
#   $1: 取得する日付  $2: searchDate  $3: 出力ファイル
# -------------------------
fetch_day() {
  local ds="$1" sd="$2" out="$3"
  local url="$BASE/S2720/search?specifyDate=${ds}&selectDate=${ds}&searchDate=${sd}"
  curl -sSL -b "$COOKIE" -c "$COOKIE" -e "$BASE/S2720/initialize" "$url" \
    | hxclean | hxnormalize -x | hxselect 'div.resultList' > "$out" || true
  [[ -s "$out" ]]
}

echo "[INFO] 対象期間: $TODAY ～ $(date -d "$TODAY +$DAYS days" +%F)"

# -------------------------
# 今日から DAYS 日後まで取得（GET のみ）
# searchDate は「直前に表示した日付」（初回は今日）を指定する
# -------------------------
prev="$TODAY"
for ((i = 0; i <= DAYS; i++)); do
  ds=$(date -d "$TODAY +$i days" +%F)
  ymd="${ds//-/}"
  out="${DIR}/${ymd}.html"

  echo "[INFO] 取得中: $ds → $out"

  if ! fetch_day "$ds" "$prev" "$out"; then
    echo "[WARN] $ds は resultList が空でした (searchDate=$prev)"
  fi

  prev="$ds"
  sleep 1
done

echo "[INFO] 完了しました。"
