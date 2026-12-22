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
# Haiku on Claude Agent for now; see the haiku alias under opencode.
function global:researcher { Set-Location -LiteralPath (Join-Path $env:CODING 'researcher'); haiku @args }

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

# --- opencode ---------------------------------------------------------------
# `opencode` is the normal CLI. Its model picker does not list Claude Agent
# models, so the aliases below create the session on the shared service with
# the model set, then attach the TUI to that session.
# An optional first argument sets the thinking level: `opus high`, `cmd max`.
# The last level wins, so it overrides an alias's own default.
function global:__opencode-with-model {
    # No param block: `-s` (opencode's --session) would bind as -Selector.
    $Selector = $args[0]
    $provider, $id = $Selector -split '/', 2
    $model = @{ providerID = $provider; id = $id }
    $rest = @($args | Select-Object -Skip 1)
    while ($rest.Count -and $rest[0] -in 'low', 'medium', 'high', 'xhigh', 'max') {
        $model.variant = $rest[0]
        $rest = @($rest | Select-Object -Skip 1)
    }
    # Forward slashes: backslashes would need JSON escaping on top of the shell's.
    $dir = (Get-Location).ProviderPath -replace '\\', '/'
    $body = @{
        model    = $model
        location = @{ directory = $dir }
    } | ConvertTo-Json -Compress
    $session = (opencode api POST /api/session -d $body.Replace('"', '\"') | ConvertFrom-Json).data.id
    if (-not $session) {
        Write-Error 'opencode: could not create session'
        return
    }
    opencode --session $session @rest
}
function global:cmd    { __opencode-with-model 'commandcode/deepseek/deepseek-v4.1-flash' @args }
function global:cmdc   { __opencode-with-model 'commandcode/deepseek/deepseek-v4.1-flash' @args }
function global:claude { __opencode-with-model 'claude-agent/opus' medium @args }
function global:opus   { __opencode-with-model 'anthropic/claude-opus-5-6' medium @args }
function global:haiku  { __opencode-with-model 'claude-agent/haiku' @args }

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
