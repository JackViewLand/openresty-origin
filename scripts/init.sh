#!/usr/bin/env bash
# 新環境初始化（本機實驗環境）：檢查 docker、確認目錄結構、驗證 compose 設定，
# 完整模式再 build 映像檔。不會啟動容器、不會申請憑證、不連任何主機。
# 可重複執行。
#
# 用法：
#   scripts/init.sh           檢查 + docker compose build + 自我檢查
#   scripts/init.sh --check   只檢查工具、目錄與 compose 設定，不 build
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

CHECK_ONLY=0
case "${1:-}" in
  --check) CHECK_ONLY=1 ;;
  "") ;;
  *) echo "用法：scripts/init.sh [--check]" >&2; exit 2 ;;
esac

echo "==> 檢查必要工具"
missing=()
command -v docker >/dev/null 2>&1 || missing+=("docker：brew install --cask docker（Docker Desktop）")
if command -v docker >/dev/null 2>&1 && ! docker compose version >/dev/null 2>&1; then
  missing+=("docker compose v2：隨 Docker Desktop 安裝")
fi
if [ "${#missing[@]}" -gt 0 ]; then
  echo "❌ 缺少以下工具，請先安裝："
  for m in "${missing[@]}"; do echo "   - ${m}"; done
  exit 1
fi
if ! docker info >/dev/null 2>&1; then
  echo "❌ docker daemon 沒在跑，請先開 Docker Desktop（open -a Docker）" >&2
  exit 1
fi
echo "   $(docker compose version)"

echo "==> 檢查 bind mount 目錄"
# docker compose 會自動建立不存在的目錄，但會變成 root 擁有；這些目錄 git 裡都有佔位檔
for d in data openresty1/conf.d openresty1/log openresty1/cert openresty2/conf.d openresty2/log openresty2/cert certbot/conf certbot/www goapi; do
  if [ -d "$d" ]; then
    :
  elif [ "$CHECK_ONLY" = "1" ]; then
    echo "   ⚠️  缺少目錄 ${d}"
  else
    mkdir -p "$d" && echo "   已建立 ${d}"
  fi
done
echo "   OK"

echo "==> 憑證狀態"
if ls certbot/conf/live/*/fullchain.pem >/dev/null 2>&1; then
  echo "   certbot/conf/live/ 有 Let's Encrypt 憑證：$(ls certbot/conf/live | grep -v README | tr '\n' ' ')"
else
  echo "   certbot/conf/ 沒有 Let's Encrypt 憑證（本機實驗環境正常；需要時用 ./create_cert.sh 申請）"
fi

echo "==> 驗證 docker compose 設定"
docker compose config -q
echo "   docker compose config OK"

echo "==> 檢查本機埠是否被占用（80 / 443 / 5066 / 8080 / 5000）"
for p in 80 443 5066 8080 5000; do
  if lsof -nP -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "   ⚠️  port ${p} 已被占用，docker compose up 會失敗：lsof -nP -iTCP:${p} -sTCP:LISTEN"
  fi
done

if [ "$CHECK_ONLY" = "1" ]; then
  echo
  echo "檢查完成。執行 scripts/init.sh（不帶 --check）會 build openresty 與 goapi 映像檔。"
  exit 0
fi

echo "==> docker compose build（openresty1 的映像 openresty:1.27.1.2-13 也給 openresty2 用）"
docker compose build

echo
echo "下一步："
echo "  啟動：docker compose up -d"
echo "  測試：curl http://127.0.0.1/ ; curl http://127.0.0.1:5066/api/dict/status"
echo "  log ：tail -f openresty1/log/error.log"
echo "  憑證：本機通常不需要；要練習流程用 STAGING=1 ./create_cert.sh <域名>（需 DNS 指向本機且 80 對外開放）"
