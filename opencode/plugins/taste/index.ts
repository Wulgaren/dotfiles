import { Plugin } from "@opencode/plugin"
import { homedir } from "node:os"
import { loadTaste, tasteDirectories } from "./taste.ts"

// Command Code's taste files are plain markdown that CLAUDE.md/AGENTS.md tell
// the agent to read. OpenCode gets the same rules injected before each model
// request, so a rule added by capture-taste applies without a restart.
export default Plugin.define({
  id: "taste",
  async setup(ctx) {
    const projectRoot = ctx.location.project.canonical || ctx.location.directory
    const directories = tasteDirectories(projectRoot, homedir())

    await ctx.session.hook("context", async (event) => {
      const taste = await loadTaste(directories)
      if (taste === "") return

      event.system.push({
        type: "text",
        text: `# User taste\n\nStanding preferences from .commandcode/taste; follow them unless the user says otherwise.\n\n${taste}`,
      })
    })
  },
})
