// Translates OpenCode tool calls into the hook protocol guard-read speaks.
// Keep this file free of OpenCode imports so node:test can exercise it.
import { resolve } from "node:path"

export type GuardRequest = {
  tool_name: string
  tool_input: Record<string, unknown>
  session_id?: string
  cwd?: string
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value)
}

function stringField(input: unknown, key: string): string | undefined {
  if (!isRecord(input)) return undefined
  const value = input[key]
  return typeof value === "string" ? value : undefined
}

function numberField(input: unknown, key: string): number | undefined {
  if (!isRecord(input)) return undefined
  const value = input[key]
  return typeof value === "number" ? value : undefined
}

// The guard resolves range budgets from absolute paths (Claude Code always
// sends absolute file_path). OpenCode's read/edit tools take workspace-relative
// paths, so resolve them first; forward slashes also keep Git Bash on Windows happy.
function guardPath(path: string, cwd: string): string {
  if (cwd === "") return path
  return resolve(cwd, path).replaceAll("\\", "/")
}

// Patch text lists one header per touched path. Every touched path gets the
// budget reset that Edit and Write get, so a later read starts fresh.
export function patchPaths(input: unknown): string[] {
  const text = stringField(input, "patchText")
  if (text === undefined) return []

  const paths: string[] = []
  for (const line of text.split(/\r?\n/)) {
    const match = /^\*\*\* (?:Add File|Update File|Delete File|Move to):\s*(.+?)\s*$/.exec(line)
    if (match && match[1] !== "") paths.push(match[1])
  }
  return paths
}

export function toolGuardRequests(tool: string, input: unknown, sessionID: string, cwd: string): GuardRequest[] {
  if (!isRecord(input)) return []

  switch (tool) {
    case "read": {
      const path = stringField(input, "path") ?? stringField(input, "filePath")
      if (path === undefined) return []
      return [
        {
          tool_name: "Read",
          tool_input: {
            file_path: guardPath(path, cwd),
            offset: numberField(input, "offset"),
            limit: numberField(input, "limit"),
          },
          session_id: sessionID,
          cwd,
        },
      ]
    }
    case "edit":
    case "write": {
      const path = stringField(input, "path") ?? stringField(input, "filePath")
      if (path === undefined) return []
      return [
        {
          tool_name: tool === "edit" ? "Edit" : "Write",
          tool_input: { file_path: guardPath(path, cwd) },
          session_id: sessionID,
          cwd,
        },
      ]
    }
    case "patch": {
      return patchPaths(input).map((path) => ({
        tool_name: "Write",
        tool_input: { file_path: guardPath(path, cwd) },
        session_id: sessionID,
        cwd,
      }))
    }
    case "subagent": {
      const agent = stringField(input, "agent") ?? stringField(input, "subagent_type") ?? stringField(input, "type")
      if (agent === undefined) return []
      const subagentType = agent.toLowerCase() === "explore" ? "Explore" : agent
      return [
        {
          tool_name: "Agent",
          tool_input: {
            subagent_type: subagentType,
            description: stringField(input, "description") ?? "",
          },
          session_id: sessionID,
          cwd,
        },
      ]
    }
    default:
      return []
  }
}

export function shellGuardRequest(input: unknown, sessionID: string, cwd: string): GuardRequest | undefined {
  const command = stringField(input, "command")
  if (command === undefined) return undefined
  return {
    tool_name: "Bash",
    tool_input: {
      // OpenCode runs the permission rules on the rewritten command, so a plain
      // cap wrapper would hide "git push" and friends from the ask rules. The
      // guard's auto mode leaves those commands uncapped and keeps the allow
      // decision on read-shaped wrappers.
      command,
      run_in_background: isRecord(input) && input.background === true,
      permission_mode: "auto",
    },
    session_id: sessionID,
    cwd,
  }
}

export function parseGuardOutput(stdout: string): { command?: string; decision?: string } {
  if (!stdout.trimStart().startsWith("{")) return {}

  try {
    const parsed: unknown = JSON.parse(stdout)
    if (!isRecord(parsed)) return {}
    const output = parsed.hookSpecificOutput
    if (!isRecord(output)) return {}
    return {
      command: stringField(output.updatedInput, "command"),
      decision: stringField(output, "permissionDecision"),
    }
  } catch {
    // Fail open, like the guard itself. A parse bug must not break every shell command.
    return {}
  }
}
