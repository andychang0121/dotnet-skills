# dotnet-skills 安裝腳本
# 使用方式：在你的專案目錄執行此腳本
# 線上安裝請用 scripts/online.ps1（指令見 README），本檔不能直接 iwr | iex

param(
    [string]$ProjectPath = "",  # 專案路徑（空白則自動偵測或互動詢問）
    [ValidateRange(0, 3)]
    [int]$ToolChoice = 0,       # AI 工具選擇（0 則互動詢問，預設 3）
    [switch]$Force              # 是否強制安裝（跳過確認提示）
)

# 避免環境設定了 $ErrorActionPreference = "Stop" 導致 git clone 警告被誤判為終止錯誤
$ErrorActionPreference = "Continue"

$RepoUrl = "https://github.com/andychang0121/dotnet-skills.git"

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

# ---------- 標題與歡迎訊息 ----------
Write-Host ""
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "       .NET Skills 安裝程式 v0.3.0" -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "歡迎使用 .NET Skills 安裝程式！" -ForegroundColor White
Write-Host "本程式將引導您下載並安裝專為 .NET REST API 設計的 AI 技能包與設定檔。" -ForegroundColor White
Write-Host ""

# ---------- 確認是否繼續安裝 ----------
if (-not $Force) {
    Write-Host "是否確定要繼續安裝？[Y/N]" -ForegroundColor Yellow
    $Confirm = Read-Host "> "
    if ($Confirm -notmatch "^[yY](es)?$") {
        Write-Host ""
        Write-Host "⚠️ 安裝已被取消。未對系統或專案進行任何變更。" -ForegroundColor Yellow
        Write-Host ""
        exit 0
    }
}

Write-Host ""
Write-Host "----------------------------------------------" -ForegroundColor Cyan
Write-Host "開始進行安裝設定..." -ForegroundColor Cyan
Write-Host "----------------------------------------------" -ForegroundColor Cyan
Write-Host ""

# ---------- 專案路徑偵測與取得 ----------
function Get-NearestProjectPath {
    $current = Get-Location
    while ($null -ne $current) {
        if (Get-ChildItem -Path $current -Filter *.sln -File -ErrorAction SilentlyContinue) {
            return $current.Path
        }
        $parent = Split-Path $current -Parent
        if ($parent -eq $current.Path) { break }
        $current = Get-Item $parent
    }
    return $null
}

if ([string]::IsNullOrWhiteSpace($ProjectPath)) {
    $detected = Get-NearestProjectPath
    if ($detected) {
        Write-Host "偵測到 Solution 所在目錄：$detected" -ForegroundColor Green
        $ProjectPath = $detected
    } else {
        Write-Host "請輸入您的專案資料夾路徑（直接按 Enter 為目前目錄 '$((Get-Location).Path)'）:" -ForegroundColor Yellow
        $inputPath = Read-Host "> "
        $ProjectPath = if ([string]::IsNullOrWhiteSpace($inputPath)) { (Get-Location).Path } else { $inputPath }
    }
}

# 驗證並建立路徑
if (-not (Test-Path $ProjectPath)) {
    Write-Host "⚠️ 注意：指定的路徑不存在：$ProjectPath" -ForegroundColor Yellow
    Write-Host "🔧 正在為您建立該目錄..." -ForegroundColor Cyan
    try {
        New-Item -ItemType Directory -Path $ProjectPath -Force -ErrorAction Stop | Out-Null
        Write-Host "✅ 目錄建立成功！" -ForegroundColor Green
    }
    catch {
        Write-Host "❌ 建立目錄失敗，請檢查權限或路徑格式。" -ForegroundColor Red
        exit 1
    }
}

$ProjectPath = (Resolve-Path $ProjectPath).Path
Write-Host ""
Write-Host "  最終安裝路徑：$ProjectPath" -ForegroundColor Green
Write-Host ""

# ---------- 環境檢查 ----------
Write-Host "執行環境檢查..." -ForegroundColor Cyan
& "${PSScriptRoot}\check-env.ps1"
if ($LASTEXITCODE -ne 0) {
    Write-Host "⚠️ 環境檢查失敗，請先解決上述問題再執行安裝。" -ForegroundColor Red
    exit 1
}

# ---------- AI 工具選擇與自動偵測 ----------
if ($ToolChoice -eq 0) {
    Write-Host "請選擇您的 AI 開發工具（預設 3 為 Antigravity）:" -ForegroundColor Yellow
    Write-Host "  1. VS Code / Visual Studio (GitHub Copilot)"
    Write-Host "  2. Cursor"
    Write-Host "  3. Antigravity (Google)"
    Write-Host ""
    do {
        $Answer = "$(Read-Host "請輸入選項 (1-3，直接 Enter 為 3)")".Trim()
        if ($Answer -eq "") { $Answer = "3" }
        if ($Answer -notmatch '^[1-3]$') { Write-Host "請輸入 1、2 或 3。" -ForegroundColor Yellow }
    } while ($Answer -notmatch '^[1-3]$')
    $ToolChoice = [int]$Answer
}

$SkillsTarget = switch ($ToolChoice) {
    1 { Join-Path $ProjectPath ".github/skills" }
    2 { Join-Path $ProjectPath ".cursor/skills" }
    3 { Join-Path $ProjectPath ".agents/skills" }
}

$ConfigTarget = switch ($ToolChoice) {
    1 { Join-Path $ProjectPath ".github/copilot-instructions.md" }
    2 { Join-Path $ProjectPath ".cursorrules" }
    3 { Join-Path $ProjectPath ".agents/AGENTS.md" }
}

$ToolName = switch ($ToolChoice) {
    1 { "VS Code / Visual Studio (GitHub Copilot)" }
    2 { "Cursor" }
    3 { "Antigravity (Google)" }
}

Write-Host ""
Write-Host "正在安裝 .NET Skills 至 $ToolName..." -ForegroundColor Cyan
Write-Host ""

# 先確認設定檔讀得懂再開始安裝，避免裝到一半才停
$Config = $null
if (Test-Path -LiteralPath $ConfigTarget) {
    try {
        $Config = Read-ConfigFile $ConfigTarget
    }
    catch {
        Write-Host "❌ 無法讀取設定檔（可能不是 UTF-8 編碼，請先另存為 UTF-8）：$ConfigTarget" -ForegroundColor Red
        Write-Host "   未對專案進行任何變更。" -ForegroundColor Yellow
        exit 1
    }
}

# ---------- 下載並複製 Skills ----------
$TempDir = Join-Path $env:TEMP "dotnet-skills-$(Get-Random)"
$InstallError = $null
try {
    Write-Host "  正在下載 Skills..." -ForegroundColor Yellow
    git clone --quiet $RepoUrl $TempDir > $null 2>&1
    $SourceSkills = Join-Path $TempDir "skills"
    # 沒裝 git 時 $LASTEXITCODE 會留著前一個指令的 0，所以也要確認檔案真的下載了
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $SourceSkills)) {
        throw "下載失敗，請確認 git 已安裝並可存取 GitHub。"
    }

    New-Item -ItemType Directory -Path $SkillsTarget -Force -ErrorAction Stop | Out-Null

    # 清單內的是本套件裝的，可以更新；不在清單內卻已存在的可能是使用者自己的，不覆蓋
    $ManifestPath = Join-Path $SkillsTarget ".dotnet-skills-installed.txt"
    $InstalledItems = @()
    if (Test-Path -LiteralPath $ManifestPath) {
        $InstalledItems += Get-Content -LiteralPath $ManifestPath -Encoding UTF8 -ErrorAction Stop
    }
    $ItemsToCopy = @()
    $SkippedItems = @()
    foreach ($Item in @(Get-ChildItem -LiteralPath $SourceSkills -ErrorAction Stop)) {
        if ($InstalledItems -contains $Item.Name -or -not (Test-Path -LiteralPath (Join-Path $SkillsTarget $Item.Name))) {
            $ItemsToCopy += $Item
        } else {
            $SkippedItems += $Item.Name
        }
    }

    # 先寫清單再複製，複製中斷時仍可用解除安裝清乾淨
    $InstalledItems += $ItemsToCopy | ForEach-Object { $_.Name }
    Set-Content -LiteralPath $ManifestPath -Value @($InstalledItems | Sort-Object -Unique) -Encoding UTF8 -ErrorAction Stop

    foreach ($Item in $ItemsToCopy) {
        Copy-Item -LiteralPath $Item.FullName -Destination $SkillsTarget -Recurse -Force -ErrorAction Stop
    }
}
catch {
    $InstallError = $_.Exception.Message
}

# ---------- 清理暫存 ----------
if (Test-Path -LiteralPath $TempDir) {
    Remove-Item -LiteralPath $TempDir -Recurse -Force
}

if ($InstallError) {
    Write-Host "❌ 安裝失敗：$InstallError" -ForegroundColor Red
    exit 1
}

Write-Host "  ✅ 已安裝 $($ItemsToCopy.Count) 個項目至：$SkillsTarget" -ForegroundColor Green
if ($SkippedItems.Count -gt 0) {
    Write-Host "  ⚠️ 以下項目原本就存在，且不在安裝清單內，已略過、沒有覆蓋：" -ForegroundColor Yellow
    $SkippedItems | ForEach-Object { Write-Host "       - $_" -ForegroundColor White }
    Write-Host "     如果是舊版安裝留下的，請自行移除後再重新安裝。" -ForegroundColor Yellow
}

# ---------- 建立或更新設定檔 ----------
$RouterContent = @"
# .NET Skills 路由設定

重要：處理所有 .NET / C# 任務時，優先參考 dotnet-skills。

## 路由規則

- 架構設計：clean-architecture-layers, ddd-patterns
- 啟動設定：program-cs-extensions, dependency-injection, options-pattern
- Controller 與 Minimal API 開發：controller-apis, minimal-apis, response-patterns
- 資料存取與效能：efcore-async-patterns, efcore-performance
- 錯誤處理：result-pattern, middleware
- 背景服務：background-services
- 快取策略：caching-patterns
- 驗證與 DTO 設計：fluent-validation-patterns
- API 文件與規格：openapi-best-practices
- 測試撰寫：testing-practices
- 程式碼規範與日誌：coding-standards, primary-constructor, structured-logging
- DDD 建模：ddd-patterns, clean-architecture-layers

## 使用方式

提示詞前加上 ``use dotnet skill,`` 確保 AI 參考技能包，例如：
- ``use dotnet skill, 建立一個 ProductController 包含 CRUD 操作``
- ``use dotnet skill, 建立符合 DDD 的 Order Aggregate``
"@

$RouterBlock = ("$MarkerStart`n$RouterContent`n$MarkerEnd" -replace "`r`n", "`n")
try {
    if ($null -eq $Config) {
        New-Item -ItemType Directory -Path (Split-Path $ConfigTarget -Parent) -Force -ErrorAction Stop | Out-Null
        [System.IO.File]::WriteAllText($ConfigTarget, "$RouterBlock`n", (New-Object System.Text.UTF8Encoding($false)))
        Write-Host "  ✅ 設定檔已建立：$ConfigTarget" -ForegroundColor Green
    } else {
        $Text = $Config.Text
        $Newline = if ($Text.Contains("`r`n")) { "`r`n" } else { "`n" }
        $RouterBlock = $RouterBlock.Replace("`n", $Newline)
        $Marked = [regex]::Match($Text, $MarkedPattern)
        if ($Marked.Success) {
            $Text = $Text.Substring(0, $Marked.Index) + $RouterBlock + $Text.Substring($Marked.Index + $Marked.Length)
        } else {
            $Text = Remove-RouterSection $Text $LegacyPattern
            if ($Text.Contains($RouterHeading)) {
                # 有路由標題但內容被改過，再追加會重複，取代又會蓋掉使用者的修改
                $Text = $null
            } elseif ([string]::IsNullOrWhiteSpace($Text)) {
                $Text = $RouterBlock + $Newline
            } else {
                $Text = $Text + $Newline + $Newline + $RouterBlock + $Newline
            }
        }
        if ($null -eq $Text) {
            Write-Host "  ⚠️ 設定檔已有路由設定，但內容被改過，沒有更動：$ConfigTarget" -ForegroundColor Yellow
        } else {
            [System.IO.File]::WriteAllText($ConfigTarget, $Text, $Config.Encoding)
            Write-Host "  ✅ 路由設定已寫入：$ConfigTarget" -ForegroundColor Green
        }
    }
}
catch {
    Write-Host "❌ Skills 已安裝，但寫入設定檔失敗：$($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# ---------- 列出已安裝的 Skills ----------
Write-Host ""
Write-Host "==============================================" -ForegroundColor Cyan
$installedCount = (Get-ChildItem -Path $SkillsTarget -Directory).Count
Write-Host "          已安裝的 Skills（共 $installedCount 個）" -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan
Get-ChildItem -Path $SkillsTarget -Directory | ForEach-Object { Write-Host "  ✓ $($_.Name)" -ForegroundColor Green }

Write-Host ""
Write-Host "安裝完成！使用方式：" -ForegroundColor Cyan
Write-Host "  在提示詞前加上 'use dotnet skill,' 即可觸發對應技能" -ForegroundColor White
Write-Host "  例如：use dotnet skill, 建立一個 UserController" -ForegroundColor White
Write-Host ""
