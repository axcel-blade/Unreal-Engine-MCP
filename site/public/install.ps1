# UnrealEngineMCP remote installer for Windows
# Usage:
#   irm https://axcel-blade.github.io/Unreal-Engine-MCP/install.ps1 | iex
#   & ([scriptblock]::Create((irm https://axcel-blade.github.io/Unreal-Engine-MCP/install.ps1))) -Uninstall
# Save this file as UTF-8 without BOM. A BOM breaks irm|iex on Windows PowerShell 5.1.

param(
    # Remove Unreal Engine MCP instead of installing it.
    [switch]$Uninstall
)
$ErrorActionPreference = "Stop"

$RepoUrl = "https://github.com/axcel-blade/Unreal-Engine-MCP.git"
$Branch = if ($env:UE_MCP_BRANCH) { $env:UE_MCP_BRANCH } else { "main" }
$InstallDir = if ($env:UE_MCP_HOME) {
    $env:UE_MCP_HOME
} else {
    Join-Path $env:USERPROFILE "UE-MCP"
}

# ---------------------------------------------------------------- uninstall
# Says what would be lost if the clone was deleted. Empty: nothing.
function Get-UnsavedWork([string]$Dir) {
    $ErrorActionPreference = "Continue"
    if (git -C $Dir status --porcelain -- . ":(exclude)uv.lock" 2>$null) { return "it has changed files" }
    if (git -C $Dir log --branches --not --remotes --oneline 2>$null) { return "it has commits that are not on GitHub" }
    if (git -C $Dir stash list 2>$null) { return "it has stashed changes" }
}

function Uninstall-Server {
    $project = Join-Path $InstallDir "pyproject.toml"
    if (-not ((Test-Path $project) -and ((Get-Content $project -Raw) -match '(?m)^name = "unreal-engine-mcp"'))) {
        throw "Unreal Engine MCP is not installed in $InstallDir. For another folder set UE_MCP_HOME. Nothing was removed."
    }
    $dir = (Resolve-Path $InstallDir).Path
    if (-not (Get-Command uv -ErrorAction SilentlyContinue)) { $env:Path = "$(Join-Path $env:USERPROFILE '.local\bin');$env:Path" }
    if (-not (Get-Command uv -ErrorAction SilentlyContinue)) { throw "uv is needed to uninstall: https://docs.astral.sh/uv/" }

    $temp = Join-Path ([IO.Path]::GetTempPath()) ("unreal-engine-mcp-uninstall-" + [guid]::NewGuid().ToString("N"))
    [void](New-Item -ItemType Directory $temp)
    Push-Location $temp  # outside the clone, so that nothing in it is in use
    try {
        $script = Join-Path $dir "site\public\uninstall.py"
        if (Test-Path $script) { Copy-Item $script "uninstall.py" }
        else { Invoke-WebRequest "https://axcel-blade.github.io/Unreal-Engine-MCP/uninstall.py" -OutFile "uninstall.py" -UseBasicParsing }
        uv run --no-project python "uninstall.py" $dir
        if ($LASTEXITCODE -ne 0) { throw "Could not remove Unreal Engine MCP from the AI clients. The folder $dir was kept." }
    } finally {
        Pop-Location
        Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
    }

    $why = if (-not (Test-Path (Join-Path $dir ".git"))) { "it is not a Git clone" }
        elseif (-not (Get-Command git -ErrorAction SilentlyContinue)) { "Git is not there to check it for changes" }
        else { Get-UnsavedWork $dir }
    if ($why) {
        Write-Warning "Kept $dir, because $why. Delete it yourself if you do not need it."
    } else {
        if ($PWD.Path.StartsWith($dir, [StringComparison]::OrdinalIgnoreCase)) { Set-Location $env:USERPROFILE }
        try { Remove-Item $dir -Recurse -Force } catch { throw "Some files are in use. Quit your AI clients and run this again. ($_)" }
        Write-Host "Removed $dir"
    }
    Write-Host "Unreal Engine MCP was removed. Restart your AI clients." -ForegroundColor Green
    Write-Host "Not touched: Git, uv, Python, Node.js, pnpm, and the .ue-mcp.bak copies of client configs."
    Write-Host "The plugin stays in your Unreal projects. To remove it, delete Plugins/UnrealEngineMCP in each project."
}

if ($Uninstall -or $env:UE_MCP_UNINSTALL -eq "1") {
    Uninstall-Server
    return
}

Write-Host "UnrealEngineMCP installer for Windows" -ForegroundColor Cyan
Write-Host "Install dir: $InstallDir"
Write-Host "Branch:      $Branch"

# Adds the folders that installers put on PATH and keeps the entries this session already has.
function Refresh-Path {
    $paths = @(
        [Environment]::GetEnvironmentVariable("Path", "Machine"),
        [Environment]::GetEnvironmentVariable("Path", "User"),
        (Join-Path $env:USERPROFILE ".local\bin"),
        (Join-Path $env:ProgramFiles "Git\cmd"),
        (Join-Path $env:ProgramFiles "nodejs"),
        (Join-Path $env:APPDATA "npm"),
        (Join-Path $env:LOCALAPPDATA "pnpm"),
        (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links"),
        $env:Path
    )
    $env:Path = (($paths -join ";") -split ";" | Where-Object { $_ } | Select-Object -Unique) -join ";"
}

# Returns the path of the first copy of a program that really runs. This skips the Microsoft
# Store placeholder for python, and the .ps1 versions of npm and pnpm, which the default
# Windows execution policy blocks.
function Find-Program([string]$Name) {
    $ErrorActionPreference = "Continue"  # error output of a program must not stop the installer
    foreach ($command in @(Get-Command $Name -CommandType Application -All -ErrorAction SilentlyContinue)) {
        try { $output = & $command.Source --version 2>$null } catch { continue }
        if ($LASTEXITCODE -eq 0 -and $output) { return $command.Source }
    }
}

# Check the program again afterwards: winget also reports an error when nothing had to be done.
function Install-WithWinget([string]$PackageId, [string]$DisplayName) {
    $winget = Find-Program "winget"
    if (-not $winget) { return }
    Write-Host "Installing $DisplayName via winget ($PackageId)..."
    & $winget install "--id=$PackageId" -e --source winget --accept-package-agreements --accept-source-agreements | Out-Host
    Refresh-Path
}

function Ensure-Git {
    if (Find-Program "git") { return }
    Install-WithWinget "Git.Git" "Git for Windows"
    if (-not (Find-Program "git")) {
        throw "git is required and could not be auto-installed. Install Git for Windows (https://git-scm.com/download/win), open a new terminal, and re-run."
    }
}

function Ensure-Uv {
    if (Find-Program "uv") { return }
    Install-WithWinget "astral-sh.uv" "uv"
    if (-not (Find-Program "uv")) {
        Write-Host "winget install failed or unavailable; trying uv bootstrap script..."
        # A separate process, because the script refuses to run under the default execution policy.
        powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "irm https://astral.sh/uv/install.ps1 | iex" | Out-Host
        Refresh-Path
    }
    if (-not (Find-Program "uv")) {
        throw "uv not found after install. Open a new terminal and re-run."
    }
}

function Ensure-Python {
    if ((Find-Program "python") -or (Find-Program "py")) { return }
    Install-WithWinget "Python.Python.3.12" "Python 3.12"
    if (-not ((Find-Program "python") -or (Find-Program "py"))) {
        Write-Warning "Python could not be auto-installed. Continuing because uv downloads and manages Python for this project."
    }
}

function Ensure-Node {
    if (Find-Program "node") { return }
    Install-WithWinget "OpenJS.NodeJS.LTS" "Node.js LTS"
    if (-not (Find-Program "node")) {
        Write-Warning "Node.js could not be auto-installed. Install Node.js LTS manually if needed: https://nodejs.org"
    }
}

function Ensure-Pnpm {
    if (Find-Program "pnpm") { return }
    $npm = Find-Program "npm"
    if ($npm) {
        Write-Host "Installing pnpm via npm..."
        & $npm install -g pnpm@10 | Out-Host
        Refresh-Path
    }
    if (-not (Find-Program "pnpm")) { Install-WithWinget "pnpm.pnpm" "pnpm" }
    if (-not (Find-Program "pnpm")) {
        Write-Warning "pnpm could not be auto-installed. Run 'npm install -g pnpm@10' in a new terminal if needed."
    }
}

function Ensure-Repo {
    if (Test-Path (Join-Path $InstallDir ".git")) {
        Write-Host "Updating existing clone..."
        Set-Location $InstallDir
        # uv.lock is regenerated by `uv sync`; discard local edits so checkout/pull can proceed.
        git checkout -- uv.lock 2>$null
        # Explicit refspec so single-branch clones (e.g. old develop installs) can switch branches.
        git fetch origin "+refs/heads/${Branch}:refs/remotes/origin/${Branch}"
        git checkout -B $Branch "origin/$Branch"
        return
    }
    if (Test-Path $InstallDir) {
        throw "Directory exists but is not a git repo: $InstallDir. Set UE_MCP_HOME or remove it."
    }
    Write-Host "Cloning $RepoUrl ($Branch)..."
    git clone --branch $Branch --single-branch $RepoUrl $InstallDir
    Set-Location $InstallDir
}

function Save-JsonNoBom([string]$Path, $Object) {
    $text = $Object | ConvertTo-Json -Depth 20
    $utf8NoBom = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $text + [Environment]::NewLine, $utf8NoBom)
}

function Add-McpServer([string]$ConfigPath, [string]$RepoRoot) {
    if (-not (Test-Path $ConfigPath)) { return $false }
    $backup = "$ConfigPath.ue-mcp.bak"
    Copy-Item $ConfigPath $backup -Force
    $json = Get-Content $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $json.mcpServers) {
        $json | Add-Member -NotePropertyName mcpServers -NotePropertyValue (@{}) -Force
    }
    $entry = [pscustomobject]@{
        command = "uv"
        args    = @("run", "--directory", "$RepoRoot", "unreal-engine-mcp")
        env     = [pscustomobject]@{
            UNREAL_ENGINE_MCP_HOST = "127.0.0.1"
            UNREAL_ENGINE_MCP_PORT = "55557"
            UNREAL_ENGINE_MCP_SECURITY_MODE = "safe"
        }
    }
    $json.mcpServers | Add-Member -NotePropertyName unreal-engine-mcp -NotePropertyValue $entry -Force
    Save-JsonNoBom $ConfigPath $json
    Write-Host "Updated $ConfigPath (backup: $backup)"
    return $true
}

Write-Host "Checking and auto-installing prerequisites (Git, uv, Python, Node.js, pnpm)..."
Ensure-Git
Ensure-Uv
Ensure-Python
Ensure-Node
Ensure-Pnpm
Ensure-Repo

Write-Host "Syncing project with uv..."
uv sync
if ($LASTEXITCODE -ne 0) { throw "uv sync failed (exit code $LASTEXITCODE)." }

$cursor = Join-Path $env:USERPROFILE ".cursor\mcp.json"
$claude = Join-Path $env:APPDATA "Claude\claude_desktop_config.json"
[void](Add-McpServer $cursor $InstallDir)
[void](Add-McpServer $claude $InstallDir)

Write-Host ""
Write-Host "Next steps:" -ForegroundColor Green
Write-Host "1. Install the plugin into your Unreal project:"
Write-Host '   uv run python scripts/install_plugin.py --project "D:\Path\To\YourProject.uproject"'
Write-Host "2. Open the project, enable UnrealEngineMCP and Editor Scripting Utilities, then compile/restart"
Write-Host "3. Confirm Output Log: bridge listening on 127.0.0.1:55557"
Write-Host "4. Fully quit and reopen your MCP client (Cursor / Claude Desktop)"
Write-Host "Done. Repo: $InstallDir"
