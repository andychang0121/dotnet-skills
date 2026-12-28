# dotnet-skills 解除安裝腳本
# 使用方式：在你的專案目錄執行此腳本
# .\scripts\uninstall.ps1

param(
    [string]$ProjectPath = "",  # 專案路徑（空白則互動詢問）
    [ValidateRange(0, 3)]
    [int]$ToolChoice = 0,       # AI 工具選擇（0 則互動詢問）
    [switch]$Force              # 是否強制執行（跳過確認提示）
)

# 避免環境設定了 $ErrorActionPreference = "Stop" 導致命令失敗
$ErrorActionPreference = "Continue"

# 修正中文亂碼問題
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

# 讀取設定檔並記住原編碼，寫回時才不會改掉；不是 UTF-8／UTF-16 時丟例外，避免寫成亂碼
function Read-ConfigFile([string]$Path) {
    $Bytes = [System.IO.File]::ReadAllBytes($Path)
    $Encoding = New-Object System.Text.UTF8Encoding($false, $true)
    if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) {
        $Encoding = New-Object System.Text.UTF8Encoding($true, $true)
    } elseif ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) {
        $Encoding = [System.Text.Encoding]::Unicode
    } elseif ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) {
        $Encoding = [System.Text.Encoding]::BigEndianUnicode
    }
    $Skip = $Encoding.GetPreamble().Length
    return [PSCustomObject]@{
        Text     = $Encoding.GetString($Bytes, $Skip, $Bytes.Length - $Skip)
        Encoding = $Encoding
    }
}

# 以下路由段落的比對規則，install.ps1 與 uninstall.ps1 各有一份（兩支都要能單獨執行），修改時要同步
$MarkerStart = "<!-- dotnet-skills:start -->"
$MarkerEnd = "<!-- dotnet-skills:end -->"
$RouterHeading = "# .NET Skills 路由設定"
$MarkedPattern = "$MarkerStart(?s:(?!$MarkerStart).)*?$MarkerEnd"
# 舊版沒有標記，只認得安裝程式寫過的內容；使用者改過的不會符合，以免誤刪
# v0.1.0 的反引號被 PowerShell 當成跳脫字元，寫出的內容沒有反引號，`v 還變成垂直定位字元
$LegacyPattern = (@(
    '# \.NET Skills 路由設定\r?\n\r?\n重要：處理所有 \.NET / C# 任務時，優先參考 dotnet-skills。\r?\n\r?\n## 路由規則\r?\n'
    '(?:\r?\n- (?:架構設計|啟動設定|Controller 開發|Controller 與 Minimal API 開發|資料存取|資料存取與效能|錯誤處理|背景服務|快取策略|驗證與 DTO 設計|API 文件與規格|測試撰寫|程式碼規範|程式碼規範與日誌|DDD 建模)：[a-z0-9, -]+)+'
    '(?:\r?\n\r?\n## 使用方式\r?\n\r?\n提示詞前加上 `?use dotnet skill,`? 確保 AI 參考技能包，例如：'
    '\r?\n- `?use dotnet skill, 建立一個 ProductController 包含 CRUD 操作`?\r?\n- `?use dotnet skill, 建立符合 DDD 的 Order Aggregate`?'
    '(?:\r?\n\r?\n## 程式碼規範（所有 \.NET 任務都必須遵守）\r?\n\r?\n- 所有欄位必須有一列式 `?<summary>`? XML 文件\r?\n- 所有方法必須有繁體中文說明與使用範例'
    '\r?\n- 使用明確型別宣告（禁止溺用 (?:`?v|\v)ar`?）\r?\n- 簡單方法使用 Expression-body \(`?=>`?\))?)?'
    '(?=\s*\z|\r?\n\r?\n)(?!\s*## 使用方式)'
) -join '')

function Remove-RouterSection([string]$Text, [string]$Pattern) {
    while ($true) {
        $Match = [regex]::Match($Text, "(?:\r?\n){0,2}(?:$Pattern)(?:\r?\n)?")
        if (-not $Match.Success) { return $Text }
        $Before = $Text.Substring(0, $Match.Index)
        $After = $Text.Substring($Match.Index + $Match.Length)
        if ($Before -eq "") {
            $After = $After.TrimStart("`r", "`n")
        } elseif ($After -ne "" -and $Before -notmatch '\n\z' -and $After -notmatch '\A\r?\n') {
            $Before += "`n"
        }
        $Text = $Before + $After
    }
}

# 標題與歡迎訊息
Write-Host ""
Write-Host "==============================================" -ForegroundColor Red
Write-Host "      .NET Skills 解除安裝程式 v0.3.0" -ForegroundColor Red
Write-Host "==============================================" -ForegroundColor Red
Write-Host ""
Write-Host "本程式將引導您從專案中移除所有的 .NET Skills 技能包與 AI 路由設定。" -ForegroundColor White
Write-Host ""

# 確認是否繼續解除安裝
if (-not $Force) {
    Write-Host "是否確定要解除安裝並移除相關檔案？[Y/N]" -ForegroundColor Yellow
    $Confirm = Read-Host "> "
    if ($Confirm -notmatch "^[yY](es)?$") {
        Write-Host ""
        Write-Host "⚠️ 解除安裝已被取消。未進行任何變更。" -ForegroundColor Yellow
        Write-Host ""
        exit 0
    }
}

Write-Host ""
Write-Host "----------------------------------------------" -ForegroundColor Red
Write-Host "開始進行解除安裝設定..." -ForegroundColor Red
Write-Host "----------------------------------------------" -ForegroundColor Red
Write-Host ""

# 詢問專案路徑
if ($ProjectPath -eq "") {
    Write-Host "請輸入您的專案資料夾路徑（直接按 Enter 為目前目錄 '$((Get-Location).Path)'）:" -ForegroundColor Yellow
    $inputPath = Read-Host "> "
    $ProjectPath = if (([string]::IsNullOrWhiteSpace($inputPath))) { (Get-Location).Path } else { $inputPath }
}

# 驗證路徑
if (-not (Test-Path $ProjectPath)) {
    Write-Host "❌ 錯誤：指定的路徑不存在：$ProjectPath" -ForegroundColor Red
    exit 1
}

$ProjectPath = (Resolve-Path $ProjectPath).Path
Write-Host ""
Write-Host "  專案路徑：$ProjectPath" -ForegroundColor Green
Write-Host ""

# 定義獲取工具路徑與名稱的輔助函式
function Get-ToolPaths($choice, $path) {
    $skills = switch ($choice) {
        1 { Join-Path $path ".github/skills" }
        2 { Join-Path $path ".cursor/skills" }
        3 { Join-Path $path ".agents/skills" }
    }
    $config = switch ($choice) {
        1 { Join-Path $path ".github/copilot-instructions.md" }
        2 { Join-Path $path ".cursorrules" }
        3 { Join-Path $path ".agents/AGENTS.md" }
    }
    $name = switch ($choice) {
        1 { "VS Code / Visual Studio (GitHub Copilot)" }
        2 { "Cursor" }
        3 { "Antigravity (Google)" }
    }
    return [PSCustomObject]@{
        Choice = $choice
        SkillsTarget = $skills
        ConfigTarget = $config
        ToolName = $name
    }
}

# 安裝程式寫在 Skills 目錄內的清單，每行一個由本套件安裝的項目名稱
$ManifestName = ".dotnet-skills-installed.txt"

# 偵測已安裝的 AI 開發工具
$ToolsToUninstall = @()

if ($ToolChoice -ne 0) {
    $ToolsToUninstall += Get-ToolPaths -choice $ToolChoice -path $ProjectPath
} else {
    # 自動掃描所有可能的工具安裝痕跡
    for ($i = 1; $i -le 3; $i++) {
        $info = Get-ToolPaths -choice $i -path $ProjectPath
        # 不能只看 Skills 目錄是否存在，使用者可能有自己的 skills
        $hasManifest = Test-Path -LiteralPath (Join-Path $info.SkillsTarget $ManifestName)
        $hasConfig = $false
        if (Test-Path $info.ConfigTarget) {
            try {
                $content = [System.IO.File]::ReadAllText($info.ConfigTarget, [System.Text.Encoding]::UTF8)
                if ($content -match "# \.NET Skills 路由設定") {
                    $hasConfig = $true
                }
            } catch {}
        }
        if ($hasManifest -or $hasConfig) {
            $ToolsToUninstall += $info
        }
    }
}

if ($ToolsToUninstall.Count -eq 0) {
    Write-Host "ℹ️ 偵測到本專案中沒有任何已安裝的 .NET Skills 技能包與設定。" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "==============================================" -ForegroundColor Red
    Write-Host "           解除安裝已結束" -ForegroundColor Red
    Write-Host "==============================================" -ForegroundColor Red
    Write-Host ""
    exit 0
}

Write-Host "偵測到以下已安裝的 AI 開發工具設定：" -ForegroundColor Cyan
foreach ($tool in $ToolsToUninstall) {
    Write-Host "  - $($tool.ToolName)" -ForegroundColor White
}
Write-Host ""

# 執行解除安裝循環
$HasFailure = $false
foreach ($Tool in $ToolsToUninstall) {
    $SkillsTarget = $Tool.SkillsTarget
    $ConfigTarget = $Tool.ConfigTarget
    $ToolName = $Tool.ToolName

    Write-Host "正在為 $ToolName 執行解除安裝..." -ForegroundColor Red
    Write-Host ""

    # 1. 只刪除安裝清單內的 Skills，保留使用者自己的
    $ManifestPath = Join-Path $SkillsTarget $ManifestName
    if (Test-Path -LiteralPath $ManifestPath) {
        $FailedItems = @()
        $RemovedCount = 0
        foreach ($Item in @(Get-Content -LiteralPath $ManifestPath -Encoding UTF8)) {
            if ([string]::IsNullOrWhiteSpace($Item)) { continue }
            # 清單可能被手動改過，只接受單純的名稱，避免刪到 Skills 目錄以外
            if ($Item -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') {
                Write-Host "  ⚠️ 清單中的名稱不合法，已略過：$Item" -ForegroundColor Yellow
                continue
            }
            $ItemPath = Join-Path $SkillsTarget $Item
            if (-not (Test-Path -LiteralPath $ItemPath)) { continue }
            try {
                Remove-Item -LiteralPath $ItemPath -Recurse -Force -ErrorAction Stop
                $RemovedCount++
            }
            catch {
                $FailedItems += $Item
                $HasFailure = $true
                Write-Host "  ❌ 移除失敗：$($ItemPath)（$($_.Exception.Message)）" -ForegroundColor Red
            }
        }
        Write-Host "  ✅ 已移除 $RemovedCount 個由本套件安裝的項目：$SkillsTarget" -ForegroundColor Green

        try {
            if ($FailedItems.Count -gt 0) {
                # 留下失敗的項目，重跑解除安裝時可以再試
                Set-Content -LiteralPath $ManifestPath -Value $FailedItems -Encoding UTF8 -ErrorAction Stop
            } else {
                Remove-Item -LiteralPath $ManifestPath -Force -ErrorAction Stop
                if (@(Get-ChildItem -LiteralPath $SkillsTarget -Force -ErrorAction Stop).Count -eq 0) {
                    Remove-Item -LiteralPath $SkillsTarget -Force -ErrorAction Stop
                } else {
                    Write-Host "  ℹ️ Skills 目錄內還有其他項目，已保留。" -ForegroundColor Yellow
                }
            }
        }
        catch {
            $HasFailure = $true
            Write-Host "  ❌ 清理安裝清單或 Skills 目錄失敗：$($_.Exception.Message)" -ForegroundColor Red
        }
    } elseif (Test-Path -LiteralPath $SkillsTarget) {
        Write-Host "  ⚠️ 找不到安裝清單（可能由舊版安裝），無法分辨哪些是本套件的 Skills，因此未刪除。" -ForegroundColor Yellow
        Write-Host "     請自行檢查並移除：$SkillsTarget" -ForegroundColor Yellow
        Get-ChildItem -LiteralPath $SkillsTarget | ForEach-Object { Write-Host "       - $($_.Name)" -ForegroundColor White }
    } else {
        Write-Host "  ℹ️ 找不到 Skills 目錄，跳過此步驟。" -ForegroundColor Yellow
    }

    # 2. 復原或刪除設定檔
    if (Test-Path $ConfigTarget) {
        try {
            $Config = Read-ConfigFile $ConfigTarget
            $RestoredContent = Remove-RouterSection $Config.Text "$MarkedPattern|$LegacyPattern"

            if ($RestoredContent -cne $Config.Text) {
                if ([string]::IsNullOrWhiteSpace($RestoredContent)) {
                    # 只剩路由設定，代表檔案是安裝時建立的
                    Remove-Item -LiteralPath $ConfigTarget -Force -ErrorAction Stop
                    Write-Host "  ✅ 設定檔已刪除（內容只有路由設定）：$ConfigTarget" -ForegroundColor Green
                } else {
                    [System.IO.File]::WriteAllText($ConfigTarget, $RestoredContent, $Config.Encoding)
                    Write-Host "  ✅ 已移除路由設定，保留您的其他設定：$ConfigTarget" -ForegroundColor Green
                }
            }

            if ($RestoredContent.Contains($RouterHeading)) {
                Write-Host "  ⚠️ 路由設定的內容被改過，無法分辨哪些是您加的，請自行移除：$ConfigTarget" -ForegroundColor Yellow
            } elseif ($RestoredContent -ceq $Config.Text) {
                Write-Host "  ℹ️ 設定檔中未包含本技能包的路由設定，未做變更。" -ForegroundColor Yellow
            }
        }
        catch {
            $HasFailure = $true
            Write-Host "  ❌ 處理設定檔失敗，未更動（可能不是 UTF-8 編碼）：$($_.Exception.Message)" -ForegroundColor Red
        }
    } else {
        Write-Host "  ℹ️ 找不到設定檔，跳過此步驟。" -ForegroundColor Yellow
    }
    Write-Host ""
}

if ($HasFailure) {
    Write-Host "❌ 部分項目沒有移除，請依上方訊息處理後再執行一次。" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "==============================================" -ForegroundColor Red
Write-Host "           解除安裝完成！" -ForegroundColor Red
Write-Host "==============================================" -ForegroundColor Red
Write-Host ""

