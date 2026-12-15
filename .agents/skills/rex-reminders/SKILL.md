---
name: rex-reminders
description: Use when the user asks for a reminder, alarm, or recurring routine that opens a Rex session at a set time on Windows, asks what is scheduled, asks to cancel one, or reports that a reminder never opened. Covers one-off, daily and weekly repeats, a text line or a command in the tab, and the fire log that explains a miss.
---

# Rex reminders

Windows Task Scheduler plus `rex new`. A scheduled task fires at the set time and opens a Rex session, the same session the Rex app lists.

```powershell
$reminder = "$env:USERPROFILE\.agents\skills\rex-reminders\scripts\rex-reminder.ps1"
```

## Create

`-At` takes an absolute local time, `yyyy-MM-dd HH:mm` or `HH:mm`, so resolve "tomorrow at 8" before the call.

```powershell
& $reminder -Name "elbows" -At "2026-12-16 08:00" -Text "Check the elbows at the desk"
```

`-Text` prints one line in a tab titled `Reminder: elbows` and leaves the tab open. `-Command` runs PowerShell code in that tab instead, for a reminder that should start work:

```powershell
& $reminder -Name "flaky test" -At "2026-12-16 09:30" -Command "claude 'run the suite and explain the failure'"
```

`-At` also sets the time of day when you add `-Repeat Daily`, or `-Repeat Weekly -Day Monday,Thursday`. `-WorkingDirectory` sets the tab's folder, defaulting to the home folder. `-Focus` selects the new session in the connected Rex app, so the phone jumps to it.

The name is slugged to lowercase letters, digits, `_` and `-`, and the slug is what `-Fire` and `-Remove` take. `zz test` becomes `zz-test`.

## Fire it once

`-Fire <slug>` runs a saved reminder immediately and leaves the schedule alone. Run it for every reminder the user relies on, then read the tab. Done when the tab shows the text or the command's output.

## List and remove

```powershell
& $reminder -List
& $reminder -Remove "elbows"
```

`-List` prints the next run time and the reminder text for each task named `RexReminder-*`.

## Why a reminder never fired

Read `%LOCALAPPDATA%\rex-reminders\fire.log` first. A line without the matching "created session" line means the fire reached Rex and `rex new` failed, and the `rex` skill covers that side.

The task itself is `RexReminder-<slug>`. `Get-ScheduledTask <name> | Get-ScheduledTaskInfo` reports `NextRunTime` and `LastTaskResult`. Check `LastTaskResult` before rerunning anything.

## Limits

The task runs as the signed-in user with `LogonType Interactive`, so it stores no password, fires while the session is locked, and skips a signed-out machine until the next logon via `StartWhenAvailable`.

Settings live in `%LOCALAPPDATA%\rex-reminders\<slug>.json` and the task action calls this script with `-Fire <slug>`. Moving or deleting the `rex-reminders` folder breaks every task already scheduled, so re-create them after a move.
