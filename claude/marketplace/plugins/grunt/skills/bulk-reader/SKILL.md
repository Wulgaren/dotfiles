---
name: bulk-reader
description: Ask a cheap worker one question about large files and get line-cited bullets back, without loading the files. Use before reading a file or range over 400 lines, when a question spans several files, or when the grunt guard blocks a read.
---

# bulk-reader

Sends files to a cheap worker model and returns a short bullet answer led by file and line. The files stay out of your context.

## Workflow

1. **Ask.** One specific question per call, naming every file the answer may need:

   ```
   ~/.claude/local-marketplace/plugins/grunt/scripts/bulk-read --question "How does token refresh work?" --paths src/auth.ts src/client.ts
   ```

   Run it as a standalone command, with nothing chained before or after it. In Codex, set `sandbox_permissions: "require_escalated"` and write the path out in full (`/Users/natios/.claude/local-marketplace/plugins/grunt/scripts/bulk-read` on this Mac): the worker needs network, and `~/.codex/rules/grunt.rules` approves only a standalone call on the full path. If an approval reviewer rejects it, take the rejection as final and read the code yourself in ranges of 400 lines or fewer.

2. **Narrow.** Treat the bullets as a map. When you will edit or cite code, read only the ranges the bullets name, 400 lines or fewer each.

3. **Follow up.** A new question on the same files is another call. Re-sending is cheap.

Done when you hold the answer and, for edits, the exact lines you will change.

## Reach for the real code instead

- Debugging a specific failure, or a design, security, or correctness call: read the code itself, in narrow ranges.
- Finding a symbol or string: `rg`, which is cheaper than either.

Up to about 400 KB per call, any file type.
