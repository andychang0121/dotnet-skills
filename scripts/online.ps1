# allow-no-bom
# Online entry point for "irm | iex". Keep this file ASCII-only and without BOM:
# Windows PowerShell 5.1 leaves the BOM in the downloaded text and iex then fails.
param(
    [ValidateSet("install", "uninstall")]
    [string]$Action = "install",
    [string]$BaseUrl = "https://raw.githubusercontent.com/andychang0121/dotnet-skills/master/scripts"
)

# iex runs in the caller's scope, so use a child scope to leave the user's session unchanged
& {
    $ErrorActionPreference = "Stop"
    $ProgressPreference = "SilentlyContinue"
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $WorkDir = Join-Path ([IO.Path]::GetTempPath()) "dotnet-skills-online-$([guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory -Path $WorkDir | Out-Null
    try {
        $Files = if ($Action -eq "install") { "install.ps1", "check-env.ps1" } else { , "uninstall.ps1" }
        foreach ($File in $Files) {
            Invoke-WebRequest -UseBasicParsing -Uri "$BaseUrl/$File" -OutFile (Join-Path $WorkDir $File)
        }

        # Run in a child process: "exit" in the script must not close the user's window,
        # and the downloaded file must run even if the execution policy blocks scripts
        $Exe = if ($PSVersionTable.PSEdition -eq "Core") { "pwsh" } else { "powershell" }
        & (Join-Path $PSHOME $Exe) -NoProfile -ExecutionPolicy Bypass -File (Join-Path $WorkDir "$Action.ps1")
        if ($LASTEXITCODE -ne 0) { throw "dotnet-skills $Action failed (exit code $LASTEXITCODE)." }
    }
    finally {
        Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
