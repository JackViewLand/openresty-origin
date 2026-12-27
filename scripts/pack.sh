#!/usr/bin/env bash
# 打包本專案，供新環境移植使用。
#
# 內容：整個專案目錄，含 .git（本機分支、stash、未 push 的 commit 都會帶走）
#       與沒進版控但移植需要的檔案（.env、資料、憑證等）。
# 不含：可重建的依賴與快取（venv、node_modules、build 產物等），新機跑 scripts/init.sh 重建。
#
# 用法：scripts/pack.sh [輸出目錄]
#   輸出目錄預設為 $PACK_OUT_DIR，未設定則為專案上一層的 _migration/
#   產出 <輸出目錄>/<專案名>.tar.gz 與 <專案名>.tar.gz.sha256
#
# 注意：壓縮檔內含 .env 等機密，只用 AirDrop / 隨身碟等私下管道搬運，
#       不要上傳到雲端硬碟、聊天群組或 git。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME="$(basename "$ROOT")"
PARENT="$(dirname "$ROOT")"
OUT_DIR="${1:-${PACK_OUT_DIR:-$PARENT/_migration}}"

# ---- 專案設定：可重建、不需要帶走的路徑（tar --exclude 樣式） ----
EXCLUDES=(
  '.DS_Store'
  '__pycache__'
  '*.pyc'
  '.pytest_cache'
  '.mypy_cache'
  '.ruff_cache'
  '.codegraph'
  # air 熱重載的編譯產物（goapi 容器啟動時會重編）
  "$NAME/goapi/tmp"
)
# 注意：certbot/conf/（Let's Encrypt 憑證與私鑰）、openresty*/cert/、
# openresty*/log/ 都沒有排除，一律帶走。
# ---- 專案設定：移植一定要帶、打包前確認存在的檔案（不存在只警告） ----
# （目前本機沒有任何沒進 git 卻必須帶走的檔案；certbot/conf/ 在本機是空的）
MUST_HAVE=(
)
# -------------------------------------------------------------------

cd "$ROOT"

# 1. 提醒 git 狀態（不擋，壓縮檔本來就會帶走未 commit 的修改）
if git rev-parse --git-dir >/dev/null 2>&1; then
  dirty=$(git status --porcelain | wc -l | tr -d ' ')
  [ "$dirty" != "0" ] && echo "⚠️  有 $dirty 個未 commit 的變更（會一起打包）"
  if git rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
    ahead=$(git rev-list --count '@{u}..HEAD')
    [ "$ahead" != "0" ] && echo "⚠️  有 $ahead 個 commit 還沒 push（會一起打包）"
  fi
fi

# 2. 確認必要的未版控檔案
for f in "${MUST_HAVE[@]+"${MUST_HAVE[@]}"}"; do
  [ -e "$f" ] || echo "⚠️  找不到 ${f}：新機需要手動補上"
done

# 3. 打包（以上一層為基準，壓縮檔內最上層是 <專案名>/）
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
case "$OUT_DIR/" in
  "$ROOT"/*) echo "❌ 輸出目錄不能在專案裡面：$OUT_DIR" >&2; exit 1 ;;
esac
ARCHIVE="$OUT_DIR/$NAME.tar.gz"

args=()
for e in "${EXCLUDES[@]}"; do args+=(--exclude "$e"); done

echo "📦 打包 $NAME → $ARCHIVE"
# macOS 的 bsdtar 預設會帶 AppleDouble（._*）檔案，關掉
COPYFILE_DISABLE=1 tar -czf "$ARCHIVE" "${args[@]}" -C "$PARENT" "$NAME"

( cd "$OUT_DIR" && shasum -a 256 "$NAME.tar.gz" > "$NAME.tar.gz.sha256" )
echo "✅ 完成：$(du -h "$ARCHIVE" | cut -f1)  $ARCHIVE"
echo "   新機：tar -xzf $NAME.tar.gz -C <目標上層目錄> && cd $NAME && scripts/init.sh"
