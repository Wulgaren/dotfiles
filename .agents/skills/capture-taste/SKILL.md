---
name: capture-taste
description: Claude Code only. Turn a user correction into a taste rule in Command Code's taste.md. Use when the user corrects your approach or output, edits or reverts what you wrote, or states a standing preference ("always", "from now on").
---

# Capture taste

Taste is the user's standing preferences, kept as rules in Command Code's taste files. A SessionStart hook in `claude/settings.json` loads every taste file into each Claude Code session, and Command Code learns into the same files, so both agents grow one shared set of rules. Taste is the home for preferences: write the rule here, not in a feedback memory.

## Files

- **Project**, the default: `<repo root>/.commandcode/taste/taste.md`.
- **Global**, only when the user says the rule holds in every project: `~/.commandcode/taste/taste.md`.

Command Code parses this format, so keep it exact:

```md
# Taste

## Testing

- Updates an existing test suite for a fix, and adds no new suite when the code has none, because new suites for one-line fixes are noise. Confidence: 0.8
```

One rule per bullet, the reason inside the sentence, `Confidence: 0.x` at the end. Headings are short topics (Workflow, Testing, Communication & output, Code style). Reuse an existing heading before adding one.

## Steps

Apply the correction to the current work right away. The steps below run at the end of the turn, after the task.

1. **Collect.** List every correction in this session since the last capture: explicit fixes ("no, X not Y"), the user's edits to files you wrote, repeated nudges (record where the user landed, not each step), reverts and rejections, and confirmed non-obvious choices. Done when each correction is listed with the user's words or the diff.

2. **Filter.** Keep a correction only when a fresh agent on a *different* task in this repo would make the same mistake. One-off content, functional bugs, and a misread task drop out. Read the existing taste files: a rule that already says the same thing failed, so propose a stricter rewrite with confidence +0.1; a rule that contradicts it is a conflict for the user to settle. Done when each correction is kept, dropped, a rewrite, or a conflict.

3. **Generalize.** Word each kept rule at the class level: the narrowest rule that would have prevented the mistake on the next, different task. Name the concrete value, command, tool, or file. Use the user's reason in their words; when they gave none, write your best guess and mark it *inferred*. Self-test: an agent reading only this rule would do what the user wanted. Done when every rule passes the self-test.

4. **Propose and stop.** Append to your reply:

   | # | You said | Rule | File | Confidence |
   | --- | --- | --- | --- | --- |

   List conflicts and *inferred* reasons under it, one line each. Close with: "Say `write all` or `write 1, 3`." Write nothing until the user answers.

5. **Write approved rules.** Add only the approved rules, creating the file with a `# Taste` heading when missing. A new rule starts at Confidence 0.7, or 0.8 when the user stated it outright. Done when the file holds exactly the approved changes and you have shown the added lines.
