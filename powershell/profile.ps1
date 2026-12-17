# PowerShell profile for Rex terminals on this PC.
# Rex launches bare `powershell.exe` (no -NoProfile), so this loads automatically.
# Mirrors the zsh setup: same aliases, menu completion, emacs word movement.
#
# Optional handoff to Git's zsh: create ~/.rex-zsh-handoff to turn it on and
# delete the file to turn it off. Only terminals Rex starts are affected.
#
# Startup cost of this file is appended to ~/.rex-profile-timing, so the
# PowerShell path and the zsh path can be compared.

$script:__profileT0 = [Environment]::TickCount

# --- line editing and history --------------------------------------------
# PSReadLine costs about 120 ms: the module load plus the first option call.
# Only a person at a keyboard can use it, so tools that spawn powershell.exe
# without -NoProfile skip it. A real console reports a window size; anything
# redirected does not. Rex terminals also skip it; they hand off to zsh or
# run agent shells, where the extra startup time is not worth having.
$__lineEditing = $false
if (-not $env:REX_BLOCK -and -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected) {
    try {
        $null = [Console]::WindowWidth
        $__lineEditing = $true
    } catch { }
}

if ($__lineEditing) {
    # history: share-friendly, like the zsh config
    try {
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd -ErrorAction Stop
        Set-PSReadLineOption -MaximumHistoryCount 100000 -ErrorAction Stop
    } catch { }

    # emacs mode, so M-f / M-b / C-w behave like zsh
    try {
        Set-PSReadLineOption -EditMode Emacs -ErrorAction Stop

        $pairs = @(
            @('Alt+b', 'BackwardWord'),
            @('Alt+f', 'ForwardWord'),
            @('Alt+Backspace', 'BackwardKillWord'),
            @('Ctrl+w', 'ShellBackwardKillWord'),
            @('Alt+d', 'KillWord'),
            @('Ctrl+LeftArrow', 'BackwardWord'),
            @('Ctrl+RightArrow', 'ForwardWord'),
            @('Alt+LeftArrow', 'BackwardWord'),
            @('Alt+RightArrow', 'ForwardWord'),
            @('UpArrow', 'HistorySearchBackward'),
            @('DownArrow', 'HistorySearchForward'),
            @('Tab', 'MenuComplete')
        )
        foreach ($p in $pairs) {
            try { Set-PSReadLineKeyHandler -Key $p[0] -Function $p[1] -ErrorAction Stop } catch { }
        }
    } catch { }
}

Remove-Variable __lineEditing -ErrorAction SilentlyContinue

# --- paths ----------------------------------------------------------------
$env:CODING = Join-Path $HOME 'Coding'
$env:REPOS  = 'D:\source\repos'

# --- navigation -----------------------------------------------------------
# These are functions, not aliases: a PowerShell alias substitutes a command,
# so `coding` would try to run the path instead of changing into it.
function global:__Have { param($p) return (Test-Path -LiteralPath $p) }

function global:coding { Set-Location -LiteralPath $env:CODING }
function global:repo   { Set-Location -LiteralPath $env:REPOS }
function global:researcher { Set-Location -LiteralPath (Join-Path $env:CODING 'researcher'); cmdc @args }

# Same as music-catchifier.sh: the launcher with no arguments, the CLI with them.
# Runs from the project folder and returns you to where you were.
function global:music-catchifier {
    Push-Location -LiteralPath (Join-Path $env:CODING 'music-catchifier')
    try {
        if ($args.Count) { node --import tsx src/cli.ts @args }
        else { node --import tsx src/launcher.tsx }
    } finally { Pop-Location }
}

# .dotfiles is ~/Coding/.dotfiles on the Mac and ~/dotfiles on this PC.
$global:DtTarget = @(
    (Join-Path $HOME 'Coding\.dotfiles'),
    (Join-Path $HOME 'dotfiles')
) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

if ($global:DtTarget) {
    function global:dt { Set-Location -LiteralPath $global:DtTarget }
}

# editors
if (Get-Command nvim -ErrorAction SilentlyContinue) {
    Set-Alias vim  nvim
    Set-Alias vi   nvim
    Set-Alias nano nvim

    # git status inside nvim, same as the zsh `gs` alias
    function global:gs { nvim -c 'Gedit :' @args }
}

# grep -> ripgrep, as in .zshrc
if (Get-Command rg -ErrorAction SilentlyContinue) {
    function global:grep { rg -i @args }
}

# --- deepseek (Claude Code on Command Code's Provider API) -------------------
# The same `cmd` / `cmdc` aliases as .zshrc, so both shells launch deepseek the
# same way. The script is bash, so it runs through Git Bash. Its bin dir has to
# be on PATH or the scoop `claude` shim loses sed; prepend it per call and put
# it back. A function, not an alias: PowerShell cannot alias to a bash script.
$__gitUsrBin = 'C:\Program Files\Git\usr\bin'
$__deepseek  = Join-Path $HOME '.local\bin\deepseek'
if ((Test-Path -LiteralPath (Join-Path $__gitUsrBin 'bash.exe')) -and
    (Test-Path -LiteralPath $__deepseek)) {

    function global:__deepseek {
        $gitUsrBin = 'C:\Program Files\Git\usr\bin'
        $oldPath = $env:PATH
        $env:PATH = "$gitUsrBin;$oldPath"
        try {
            & "$gitUsrBin\bash.exe" (Join-Path $HOME '.local\bin\deepseek') @args
        } finally {
            $env:PATH = $oldPath
        }
    }
    Set-Alias cmd  __deepseek
    Set-Alias cmdc __deepseek
}
Remove-Variable __gitUsrBin, __deepseek -ErrorAction SilentlyContinue

# --- bash means Git Bash ----------------------------------------------------
# C:\Windows\System32\bash.exe launches WSL, which this PC does not use. The
# user PATH cannot win over the machine PATH, so shadow the command instead.
function global:bash { & 'C:\Program Files\Git\bin\bash.exe' @args }

# --- private per-machine config ---------------------------------------------
# Work repos and paths. profile.local.ps1 sits next to the profile link in
# Documents\WindowsPowerShell, outside the dotfiles repo.
$__localProfile = Join-Path $PSScriptRoot 'profile.local.ps1'
if (Test-Path -LiteralPath $__localProfile) { . $__localProfile }

# --- record how long this profile took in a Rex terminal ------------------
try {
    if ($env:REX_BLOCK) {
        $ms = [Environment]::TickCount - $script:__profileT0
        Add-Content -LiteralPath (Join-Path $HOME '.rex-profile-timing') `
            -Value ('{0:o} powershell {1} ms' -f (Get-Date), $ms) -ErrorAction SilentlyContinue
    }
} catch { }

# --- optional handoff to Git's zsh ---------------------------------------
# Guards: only Rex terminals, never twice in one terminal, only when the
# marker file exists, and only when the zsh binary is actually there.
$zshExe    = 'C:\Program Files\Git\usr\bin\zsh.exe'
$zshMarker = Join-Path $HOME '.rex-zsh-handoff'
if ($env:REX_BLOCK -and
    -not $env:REX_SHELL_HANDOFF -and
    (Test-Path -LiteralPath $zshMarker) -and
    (Test-Path -LiteralPath $zshExe)) {

    $env:REX_SHELL_HANDOFF = '1'
    $script:__handoffT0 = [Environment]::TickCount
    try {
        $handoffMs = [Environment]::TickCount - $script:__profileT0
        Add-Content -LiteralPath (Join-Path $HOME '.rex-profile-timing') `
            -Value ('{0:o} handoff-to-zsh {1} ms' -f (Get-Date), $handoffMs) -ErrorAction SilentlyContinue
    } catch { }

    & $zshExe -l -i
    exit $LASTEXITCODE
}
