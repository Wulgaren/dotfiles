import { Plugin } from "@opencode/plugin"
import { spawn } from "node:child_process"
import { homedir } from "node:os"
import { resolve } from "node:path"
import { parseGuardOutput, shellGuardRequest, toolGuardRequests, type GuardRequest } from "./mapping.ts"

// Same guard the Claude plugin and the Cursor hook call. It owns the read
// policy; this file only translates OpenCode's tool events into its protocol.
// Forward slashes so the path also works when Git Bash starts it on Windows.
const HOME = (process.env.HOME ?? homedir()).replaceAll("\\", "/")
const SCRIPT = `${HOME}/.claude/local-marketplace/plugins/grunt/scripts/guard-read`

// Windows cannot start an extensionless shebang script directly, so route the
// guard through Git Bash there. GRUNT_BASH overrides a non-default install.
const BASH =
  process.platform === "win32" ? (process.env.GRUNT_BASH ?? "C:/Program Files/Git/bin/bash.exe") : undefined

type GuardResult = {
  code: number
  stdout: string
  stderr: string
}

function guard(request: GuardRequest): Promise<GuardResult> {
  return new Promise((resolvePromise) => {
    const child =
      BASH === undefined
        ? spawn(SCRIPT, { stdio: ["pipe", "pipe", "pipe"] })
        : spawn(BASH, [SCRIPT], { stdio: ["pipe", "pipe", "pipe"] })
    let stdout = ""
    let stderr = ""

    child.stdout.setEncoding("utf8").on("data", (chunk: string) => {
      stdout += chunk
    })
    child.stderr.setEncoding("utf8").on("data", (chunk: string) => {
      stderr += chunk
    })
    child.on("error", () => resolvePromise({ code: 0, stdout: "", stderr: "" }))
    child.on("close", (code) => resolvePromise({ code: code ?? 0, stdout, stderr }))
    child.stdin.end(JSON.stringify(request))
  })
}

function stringField(input: unknown, key: string): string | undefined {
  if (typeof input !== "object" || input === null) return undefined
  const value = (input as Record<string, unknown>)[key]
  return typeof value === "string" ? value : undefined
}

async function sessionDirectory(ctx: Plugin.Context, sessionID: string): Promise<string> {
  try {
    const session = await ctx.session.get({ sessionID })
    const directory = session.location?.directory
    if (typeof directory === "string" && directory !== "") return directory
  } catch {
    // Fall back to the plugin's location when the session lookup fails.
  }
  return ctx.location.directory
}

export default Plugin.define({
  id: "grunt",
  async setup(ctx) {
    if (process.env.GRUNT_OFF === "1") return

    await ctx.tool.hook("execute.before", async (event) => {
      if (event.tool === "shell") {
        // The guard still denies on Windows, but the cap wrapper is bash and the
        // shell tool runs PowerShell there, so leave the command alone.
        const base = await sessionDirectory(ctx, event.sessionID)
        const workdir = stringField(event.input, "workdir")
        const cwd = workdir === undefined ? base : resolve(base, workdir)
        const request = shellGuardRequest(event.input, event.sessionID, cwd)
        if (request === undefined) return

        const result = await guard(request)
        if (result.code === 2) throw new Error(result.stderr.trim())
        if (result.code !== 0 || BASH !== undefined) return

        const rewritten = parseGuardOutput(result.stdout).command
        if (rewritten === undefined) return
        ;(event.input as { command: string }).command = rewritten
        return
      }

      const cwd = await sessionDirectory(ctx, event.sessionID)
      for (const request of toolGuardRequests(event.tool, event.input, event.sessionID, cwd)) {
        const result = await guard(request)
        // Exit 2 is the guard's deny. Throwing shows the reason to the model and
        // stops the call.
        if (result.code === 2) throw new Error(result.stderr.trim())
      }
    })
  },
})
