import assert from "node:assert/strict"
import { resolve } from "node:path"
import { describe, it } from "node:test"
import { parseGuardOutput, shellGuardRequest, toolGuardRequests } from "./mapping.ts"

const repoPath = (path: string) => resolve("/repo", path).replaceAll("\\", "/")

describe("toolGuardRequests", () => {
  it("maps an OpenCode read to a guard Read with a resolved path, offset and limit", () => {
    assert.deepEqual(toolGuardRequests("read", { path: "src/a.ts", offset: 10, limit: 200 }, "ses_1", "/repo"), [
      {
        tool_name: "Read",
        tool_input: { file_path: repoPath("src/a.ts"), offset: 10, limit: 200 },
        session_id: "ses_1",
        cwd: "/repo",
      },
    ])
  })

  it("maps edit and write to budget resets for the same resolved path", () => {
    assert.equal(toolGuardRequests("edit", { path: "a.ts" }, "ses_1", "/repo")[0].tool_name, "Edit")
    assert.equal(toolGuardRequests("write", { path: "b.ts" }, "ses_1", "/repo")[0].tool_name, "Write")
    assert.deepEqual(toolGuardRequests("edit", { path: "a.ts" }, "ses_1", "/repo")[0].tool_input, {
      file_path: repoPath("a.ts"),
    })
  })

  it("resets every path touched by a patch", () => {
    const patchText = [
      "*** Begin Patch",
      "*** Update File: src/a.ts",
      "*** Move to: src/b.ts",
      "*** Add File: src/c.ts",
      "*** End Patch",
    ].join("\n")
    assert.deepEqual(
      toolGuardRequests("patch", { patchText }, "ses_1", "/repo").map((request) => request.tool_input.file_path),
      [repoPath("src/a.ts"), repoPath("src/b.ts"), repoPath("src/c.ts")],
    )
  })

  it("maps OpenCode's lowercase explore agent to the guard's Explore deny", () => {
    assert.equal(
      toolGuardRequests("subagent", { agent: "explore", description: "find files" }, "ses_1", "/repo")[0].tool_input
        .subagent_type,
      "Explore",
    )
    assert.equal(
      toolGuardRequests("subagent", { agent: "general" }, "ses_1", "/repo")[0].tool_input.subagent_type,
      "general",
    )
  })

  it("ignores non-guarded tools and missing paths", () => {
    assert.deepEqual(toolGuardRequests("glob", { pattern: "**/*" }, "ses_1", "/repo"), [])
    assert.deepEqual(toolGuardRequests("read", {}, "ses_1", "/repo"), [])
  })
})

describe("shellGuardRequest", () => {
  it("maps the shell tool and keeps background commands visible to the guard", () => {
    assert.deepEqual(shellGuardRequest({ command: "rg foo", background: true }, "ses_1", "/repo"), {
      tool_name: "Bash",
      tool_input: {
        command: "rg foo",
        run_in_background: true,
        permission_mode: "auto",
      },
      session_id: "ses_1",
      cwd: "/repo",
    })
  })

  it("has no request without a command", () => {
    assert.equal(shellGuardRequest({ workdir: "/repo" }, "ses_1", "/repo"), undefined)
  })
})

describe("parseGuardOutput", () => {
  it("reads a rewritten command and its decision", () => {
    const stdout = JSON.stringify({
      hookSpecificOutput: {
        permissionDecision: "allow",
        updatedInput: { command: "wrapped" },
      },
    })
    assert.deepEqual(parseGuardOutput(stdout), { command: "wrapped", decision: "allow" })
  })

  it("fails open on non-JSON output", () => {
    assert.deepEqual(parseGuardOutput("not json"), {})
  })
})
