[CmdletBinding(DefaultParameterSetName = 'Create')]
param(
    [Parameter(ParameterSetName = 'Create', Mandatory = $true, Position = 0)]
    [string] $Name,

    [Parameter(ParameterSetName = 'Create')]
    [string] $At,

    [Parameter(ParameterSetName = 'Create')]
    [ValidateSet('Once', 'Daily', 'Weekly')]
    [string] $Repeat = 'Once',

    [Parameter(ParameterSetName = 'Create')]
    [ValidateSet('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday')]
    [string[]] $Day,

    [Parameter(ParameterSetName = 'Create')]
    [string] $Text,

    [Parameter(ParameterSetName = 'Create')]
    [string] $Command,

    [Parameter(ParameterSetName = 'Create')]
    [string] $WorkingDirectory,

    [Parameter(ParameterSetName = 'Create')]
    [switch] $Focus,

    [Parameter(ParameterSetName = 'List', Mandatory = $true)]
    [switch] $List,

    [Parameter(ParameterSetName = 'Remove', Mandatory = $true)]
    [string] $Remove,

    [Parameter(ParameterSetName = 'Fire', Mandatory = $true)]
    [string] $Fire
)

$ErrorActionPreference = 'Stop'
$root = Join-Path $env:LOCALAPPDATA 'rex-reminders'
$prefix = 'RexReminder-'
$logPath = Join-Path $root 'fire.log'

function Write-Log([string] $Message) {
    if (-not (Test-Path -LiteralPath $root)) { New-Item -ItemType Directory -Path $root | Out-Null }
    Add-Content -LiteralPath $logPath -Value ('{0:o} {1}' -f (Get-Date), $Message)
}

function ConvertTo-Slug([string] $Value) {
    $slug = ($Value -replace '[^A-Za-z0-9_-]', '-').Trim('-').ToLowerInvariant()
    if (-not $slug) { throw "Use letters or digits in the name: '$Value'" }
    return $slug
}

function ConvertTo-ReminderTime([string] $Value) {
    $formats = @('yyyy-MM-dd HH:mm', 'yyyy-MM-dd HH:mm:ss', 'yyyy-MM-ddTHH:mm', 'yyyy-MM-ddTHH:mm:ss', 'HH:mm')
    $parsed = [datetime]::MinValue
    foreach ($format in $formats) {
        if ([datetime]::TryParseExact($Value, $format, [cultureinfo]::InvariantCulture, 'None', [ref] $parsed)) { return $parsed }
    }
    if ([datetime]::TryParse($Value, [cultureinfo]::CurrentCulture, 'None', [ref] $parsed)) { return $parsed }
    throw "-At '$Value' is not a time I can read. Use 'yyyy-MM-dd HH:mm' or 'HH:mm'."
}

function Get-RexPath {
    $command = Get-Command rex -ErrorAction SilentlyContinue
    if (-not $command) { throw 'rex is not on PATH in this shell.' }
    return $command.Source
}

function Invoke-Reminder([string] $Slug) {
    $configPath = Join-Path $root "$Slug.json"
    if (-not (Test-Path -LiteralPath $configPath)) { throw "No saved reminder named '$Slug'." }
    $config = [IO.File]::ReadAllText($configPath, [Text.Encoding]::UTF8) | ConvertFrom-Json

    $rex = if ($config.rexPath -and (Test-Path -LiteralPath $config.rexPath)) { $config.rexPath } else { Get-RexPath }
    $label = "Reminder: $($config.name)"
    $arguments = @('new', $label, '-c', $config.workingDirectory, '--json')

    if ($config.command) {
        $code = [string] $config.command
    }
    else {
        $message = ([string] $config.text) -replace "`r?`n", ' ' -replace "'", "''"
        $code = "Write-Host ''; Write-Host '  Reminder' -ForegroundColor DarkGray; Write-Host ''; Write-Host '  $message' -ForegroundColor Yellow; Write-Host ''"
    }
    $arguments += @('--keep-open', '--', 'powershell.exe', '-NoProfile', '-Command', $code)

    Write-Log "firing $Slug"
    $output = & $rex @arguments
    if ($LASTEXITCODE -ne 0) { Write-Log "rex exited $LASTEXITCODE for $Slug"; throw "rex new exited $LASTEXITCODE" }
    Write-Log "created session for $Slug"

    if ($config.focus) {
        $sessionId = ($output | Out-String | ConvertFrom-Json).session_id
        try {
            $clients = (& $rex client ls --json | Out-String | ConvertFrom-Json).clients |
                Where-Object { $_.info.kind -eq 'app' }
            foreach ($client in $clients) {
                & $rex -C $client.client_id do session.select "session_id=$sessionId" | Out-Null
            }
        }
        catch {
            Write-Log "focus failed for $Slug`: $($_.Exception.Message)"
        }
    }
}

switch ($PSCmdlet.ParameterSetName) {
    'List' {
        $tasks = Get-ScheduledTask -TaskName "$prefix*" -ErrorAction SilentlyContinue
        if (-not $tasks) { 'No reminders are scheduled.'; return }
        foreach ($task in $tasks) {
            $slug = $task.TaskName.Substring($prefix.Length)
            $configPath = Join-Path $root "$slug.json"
            $detail = ''
            if (Test-Path -LiteralPath $configPath) {
                $config = [IO.File]::ReadAllText($configPath, [Text.Encoding]::UTF8) | ConvertFrom-Json
                $detail = if ($config.command) { $config.command } else { $config.text }
            }
            $info = $task | Get-ScheduledTaskInfo
            [pscustomobject]@{
                Name     = $slug
                Next     = $info.NextRunTime
                Repeat   = if (Test-Path -LiteralPath $configPath) { $config.repeat } else { $task.State }
                Reminder = $detail
            }
        }
    }

    'Remove' {
        $slug = ConvertTo-Slug $Remove
        $task = Get-ScheduledTask -TaskName "$prefix$slug" -ErrorAction SilentlyContinue
        if (-not $task) { "No reminder named '$slug'."; return }
        Unregister-ScheduledTask -TaskName "$prefix$slug" -Confirm:$false
        $configPath = Join-Path $root "$slug.json"
        if (Test-Path -LiteralPath $configPath) { Remove-Item -LiteralPath $configPath -Force }
        "Removed $slug."
    }

    'Fire' {
        Invoke-Reminder (ConvertTo-Slug $Fire)
    }

    'Create' {
        if (-not $At) { throw 'Pass -At with the local date and time, for example -At "2026-12-16 08:00".' }
        if (-not $Text -and -not $Command) { throw 'Pass -Text for a reminder message, or -Command for something to run in the new tab.' }
        if (-not $WorkingDirectory) { $WorkingDirectory = $env:USERPROFILE }

        $slug = ConvertTo-Slug $Name
        $when = ConvertTo-ReminderTime $At
        if ($Repeat -eq 'Once' -and $when -lt (Get-Date)) { throw "-At is in the past: $when" }
        if ($Repeat -eq 'Weekly' -and -not $Day) { throw '-Repeat Weekly needs -Day, for example -Day Monday,Thursday.' }
        if (-not (Test-Path -LiteralPath $WorkingDirectory)) { throw "Working directory not found: $WorkingDirectory" }

        if (-not (Test-Path -LiteralPath $root)) { New-Item -ItemType Directory -Path $root | Out-Null }

        $config = [pscustomobject]@{
            name             = $slug
            text             = $Text
            command          = $Command
            workingDirectory = (Resolve-Path -LiteralPath $WorkingDirectory).Path
            focus            = [bool] $Focus
            repeat           = $Repeat
            days             = $Day
            at               = $when.ToString('o')
            rexPath          = Get-RexPath
        }
        $configPath = Join-Path $root "$slug.json"
        [IO.File]::WriteAllText($configPath, ($config | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))

        $trigger = switch ($Repeat) {
            'Daily' { New-ScheduledTaskTrigger -Daily -At $when }
            'Weekly' { New-ScheduledTaskTrigger -Weekly -At $when -DaysOfWeek $Day }
            default { New-ScheduledTaskTrigger -Once -At $when }
        }

        $argument = '-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}" -Fire "{1}"' -f $PSCommandPath, $slug
        $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $argument
        $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
            -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances IgnoreNew
        $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited

        Register-ScheduledTask -TaskName "$prefix$slug" -Action $action -Trigger $trigger -Settings $settings `
            -Principal $principal -Description "Rex reminder: $(if ($Command) { $Command } else { $Text })" -Force | Out-Null

        [pscustomobject]@{
            Name     = $slug
            Next     = (Get-ScheduledTask -TaskName "$prefix$slug" | Get-ScheduledTaskInfo).NextRunTime
            Repeat   = $Repeat
            Reminder = if ($Command) { $Command } else { $Text }
        }
    }
}
