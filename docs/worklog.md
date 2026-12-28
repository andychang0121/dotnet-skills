# 工作紀錄

## 紀錄

### 2026-12-28

- [Claude / Opus] 決定停止維護並封存 GitHub repo，改用微軟官方 `dotnet/skills`；`README.md` 開頭加上停止維護說明
  - 已知未修：`CreatedAtAction(nameof(GetAsync))` 範例在預設設定下會找不到路由（查文件得知，未實測）、`middleware` 範例把 `exception.Message` 回給前端、`marketplace.json` 驗證不通過
- [Claude / Opus] 移除 `sync-to-main.yml`：遠端沒有 `main` 分支，同步一律用 `sync-to-master.yml`
- [Claude / Opus] 發布 v0.3.0：安裝與解除安裝的行為有變，升 MINOR
- [Claude / Opus] 修正 `sync-to-master.yml` 與 `release.yml`：宣告 `contents: write`，同步改成合併 `origin/dev`
  - repo 的 Actions 預設權限是唯讀，原本預期 push 和建立 Release 都會被拒；從 `master` 執行時也沒有本機的 `dev` 分支
- [Claude / Opus] 修復 `generate-index.ps1` 每次 commit 都讓 `README.md` 檔尾多一個空行，PowerShell 7 還會拿掉 BOM；一併清掉累積的 29 個空行
- [Claude / Opus] 修復安裝與解除安裝腳本，已開 PR #1 到 `dev`（`fix/uninstall-keep-user-skills`）
  - 解除安裝只刪安裝清單（`.dotnet-skills-installed.txt`）內的 skill，原本會刪掉整個 skills 目錄
  - 安裝不再覆蓋使用者原有的同名 skill；設定檔的路由段落加起訖標記，解除時不動其他內容
  - 決定：舊版安裝、沒有清單檔的專案，解除時一個都不刪，只列出來；不用名稱清單猜，避免誤刪使用者的同名 skill
  - 一鍵指令改用 `irm` 執行新的 `scripts/online.ps1`：`install.ps1` 需要 BOM 才能在 PowerShell 5.1 直接執行，但有 BOM 就不能用 `irm | iex`
  - 路由段落的比對規則在 `install.ps1` 和 `uninstall.ps1` 各有一份，修改時要同步
  - PowerShell 7 與 5.1 各 33 項測試通過；線上入口只用本機 HTTP 伺服器測過，同步到 `master` 後要從 GitHub 實測一次
  - 分支從 `master` 開，因為 `dev` 落後 `master` 4 個 commit，PR 一併帶入
