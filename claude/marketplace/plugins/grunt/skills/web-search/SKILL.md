---
name: web-search
description: Search and fetch the web through a headless CommandCode worker and get cited findings back. DeepSeek launcher sessions only; native Claude and native CommandCode use their built-in web tools instead.
---

# web-search

Hands a web search to a read-only CommandCode worker, which returns cited findings without loading raw pages into this session. Only sessions started with the `deepseek` launcher may call it: the launcher sets `GRUNT_DEEPSEEK=1`, and the script refuses without it.

## Workflow

1. **Check you are in a deepseek session.** If `GRUNT_DEEPSEEK` is not `1`, do not call this script. You are in native Claude (or native CommandCode): use your built-in web tools instead.

2. **Search and digest.** The default searches, fetches the relevant hits, and digests them:

   ```
   ~/.claude/local-marketplace/plugins/grunt/scripts/web-search --query "command code web_search tool 2026"
   ```

   Add `--search-only` when titles, URLs, and snippets are enough and no page needs reading.

3. **Fetch one page.**

   ```
   ~/.claude/local-marketplace/plugins/grunt/scripts/web-search --url https://example.com/docs --question "what does it say about limits?"
   ```

4. **Cite what came back.** Findings lead with source title and URL. Carry those citations into your answer. When a finding is load-bearing, open the URL yourself before relying on it.

## Limits

- The worker is read-only: it searches and fetches, and cannot edit files or run shell commands.
- One query per call. Ask a follow-up as a new call; re-sending is cheap.
- A refusal saying this is for deepseek launcher sessions only means the session is native. Fall back to the built-in web tools and do not retry.
