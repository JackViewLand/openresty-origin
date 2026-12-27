# 新環境移植 SOP：openresty-origin

## 1. 專案簡介

OpenResty + Lua 的練習 / 實驗專案（WAF、黑名單、shared dict、websocket、hot reload 等模組），
用 docker compose 跑 `openresty1`（80/443/5066）、`openresty2`（8080，upstream）、
`goapi`（Go + air 熱重載，5000），另有按需執行的 `certbot`。

**在哪裡跑：只在本機開發 / 實驗。** 判斷依據（2026-12-27 查）：server_name 都是 `_` / `localhost`；
本機 `certbot/conf/` 是空的（從沒在本機簽過正式憑證）；infra 的主機文件（`infra/docs/host.md`、`progress.md`）
列出的正式主機服務沒有它；本機也沒有它的容器在跑。certbot 申請 / 續期流程（`create_cert.sh` / `renew_cert.sh`）
是為了「如果哪天放到有公網 IP 的主機」準備的，目前沒有在任何正式主機上使用（**待 Jack 確認**沒有在別台機器跑）。

## 2. 新機前置需求

- Docker Desktop（含 docker compose v2；舊機 v2.37.1）：`brew install --cask docker`，裝完開一次 `open -a Docker`
- 不需要在本機裝 Go / OpenResty（都在容器裡）

## 3. 舊機打包

```sh
cd ~/Documents/Jack/openresty-origin
git status && git push
docker compose ps          # 有在跑可以先 docker compose stop（不要 down -v），讓 log 停止寫入
scripts/pack.sh            # 產出 ~/Documents/Jack/_migration/openresty-origin.tar.gz(.sha256)
```

- 約 128 MB（`.git` 59 MB + `data/static` 58 MB 的影音測試檔）。
- 只排除 `goapi/tmp/`（air 編譯產物，7 MB）與快取。
- **一律帶走**：`certbot/conf/`（Let's Encrypt 憑證與私鑰，雖然本機目前是空的）、`openresty*/cert/self-sign.tar.gz`
  （自簽憑證，有進 git）、`openresty*/log/`（沒進 git 的 log）、`.claude/settings.local.json`。
- 壓縮檔可能含私鑰，只用 AirDrop 傳。

## 4. 搬運與解包

AirDrop `openresty-origin.tar.gz` 與 `.sha256` 到新機（假設在 `~/Downloads`）：

```sh
cd ~/Downloads
shasum -a 256 -c openresty-origin.tar.gz.sha256
mkdir -p ~/Documents/Jack
tar -xzf openresty-origin.tar.gz -C ~/Documents/Jack
cd ~/Documents/Jack/openresty-origin
```

## 5. 初始化

```sh
scripts/init.sh --check   # 檢查 docker / compose / daemon、bind mount 目錄、憑證狀態、compose config、本機埠占用
scripts/init.sh           # 再加上 docker compose build（openresty 1.27.1.2-13 與 goapi 映像）
docker compose up -d      # init.sh 不會自動啟動
```

init.sh 不啟動容器、不申請憑證、不連任何主機。

## 6. 需要手動處理的項目

- **Docker 映像不在壓縮檔裡**：`openresty:1.27.1.2-13` 與 goapi 映像都是本機 build 的（舊機目前也沒有 build 好的映像），新機要 `scripts/init.sh`
  （或 `docker compose build`）重建，需要網路。
- **Docker volume**：compose 全部用 bind mount（`./data`、`./openresty*/log` 等），沒有 named volume，**不需要匯出 volume**。
- **macOS 的 port 5000 被 AirPlay 接收器占用**（舊機也一樣，`lsof` 看到的是 `AirPlay`/ControlCenter）。`goapi` 對外的 5000
  會綁不起來：到「系統設定 → 一般 → AirDrop 與接力 → AirPlay 接收器」關掉，或把 compose 的 `"5000:5000"` 改成別的 host port
  （openresty1 走容器網路 `goapi:5000`，不受影響）。
- **Let's Encrypt 憑證**：本機沒有，不需要搬。若哪台機器真的跑過 `create_cert.sh`，憑證在那台的 `certbot/conf/`
  （`live/` 為 root 0700），要連同 `archive/`、`renewal/` 整個目錄一起搬，不能只搬 `live/`（裡面是 symlink）。
- **cron**：README 建議的 `renew_cert.sh` crontab 是給「有公網 IP 的主機」用的；舊機 `crontab -l` 沒有這條（本機實驗不需要）。
- **`self-sign.tar.gz`**：在 `openresty1/cert/`、`openresty2/cert/`，有進 git；`default.conf` 的 443 自簽區塊目前是註解掉的，要用時手動解開壓縮檔。
- 沒有寫死 `/Users/...` 的路徑（已 grep，排除 log 與 static）、沒有 `.env`、沒有外部 webhook。

## 7. 驗證清單

- [ ] `scripts/init.sh --check` 無錯誤（port 5000 的警告見上一節）
- [ ] `docker compose up -d` 後 `docker compose ps` 三個服務都是 running
- [ ] `curl -i http://127.0.0.1/` 有回應（Lua controller）
- [ ] `curl http://127.0.0.1:5066/api/dict/status` 回 shared dict 狀態
- [ ] `curl -i http://127.0.0.1/api/` 經 openresty1 轉到 goapi 有回應
- [ ] `docker compose logs goapi` 看到 air 編譯成功

## 8. 疑難排解

- openresty1 一啟動就退出（emerg）：多半是解析不到 `openresty2` / `goapi`，先確認這兩個容器有建立（`depends_on` 已設定）。
- 改 Lua 沒生效：見 README 的 hot reload / `openresty -s reload`。
- 不要開 http2：見 `create_cert.sh` 產生的設定檔註解（`read_body()` 問題與 nginx HTTP/2 CVE）。
