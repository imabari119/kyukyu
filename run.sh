
#!/usr/bin/env bash
set -euo pipefail

# -------------------------
# 使い方
#   ./toban_curl.sh        今日から30日後まで取得
#   ./toban_curl.sh 10     今日から10日後まで取得
# -------------------------

DAYS="${1:-30}"

BASE="https://www.iryou.teikyouseido.mhlw.go.jp/znk-web/juminkanja"
DIR="./output"
COOKIE="cookie.txt"
CITY="202"

TODAY=$(date +%F)

mkdir -p "$DIR"

# -------------------------
# Cookie初期化・都道府県選択
# -------------------------
echo "[INFO] 都道府県選択..."

curl -sSL -c "$COOKIE" \
  "$BASE/S2310/initialize?pref=38" \
  -o /dev/null

# -------------------------
# 地域選択画面
# -------------------------
echo "[INFO] 地域選択画面..."

curl -sSL -b "$COOKIE" -c "$COOKIE" \
  "$BASE/S2700/initialize" \
  -o /dev/null

# -------------------------
# 検索条件をセッションに保存
# -------------------------
echo "[INFO] 検索条件設定（市区町村コード: $CITY）..."

curl -sS -G \
  -b "$COOKIE" -c "$COOKIE" \
  -H "Accept: application/json, text/javascript, */*; q=0.01" \
  -H "Content-Type: application/json" \
  -H "ajaxFlag: true" \
  -H "X-Requested-With: XMLHttpRequest" \
  -e "$BASE/S2700/initialize" \
  --data-urlencode "shikuchosonCd[]=$CITY" \
  --data-urlencode "date=$TODAY" \
  "$BASE/S2700/search" \
  -o /dev/null

# -------------------------
# 当番医一覧画面を初期化
# -------------------------
echo "[INFO] 当番医一覧画面..."

curl -sSL \
  -b "$COOKIE" -c "$COOKIE" \
  -e "$BASE/S2700/initialize" \
  "$BASE/S2720/initialize" \
  -o /dev/null

# -------------------------
# 取得期間
# -------------------------
END_DATE=$(date -d "$TODAY +$DAYS days" +%F)

echo "[INFO] 対象期間: $TODAY ～ $END_DATE"

# -------------------------
# 日付ごとにHTMLを取得
# -------------------------
prev="$TODAY"

for ((i = 0; i <= DAYS; i++)); do

  ds=$(date -d "$TODAY +$i days" +%F)
  ymd="${ds//-/}"
  out="${DIR}/${ymd}.html"

  echo "[INFO] 取得中: $ds → $out"

  curl -sSL \
    -b "$COOKIE" -c "$COOKIE" \
    -e "$BASE/S2720/initialize" \
    "$BASE/S2720/search?specifyDate=${ds}&selectDate=${ds}&searchDate=${prev}" \
    -o "$out"

  prev="$ds"

  sleep 1

done

echo "[INFO] 完了しました。"
