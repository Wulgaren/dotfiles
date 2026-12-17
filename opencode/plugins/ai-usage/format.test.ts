import assert from "node:assert/strict"
import { describe, it } from "node:test"
import { parseUsageOutput, severity } from "./format.ts"

const SAMPLE = `Claude Code
  5h       ░░░░░░░░░░   0%  23:20
  weekly   ██████████  99%  Sat 01:00

Codex
  5h       ░░░░░░░░░░   0%  Fri 00:17
  weekly   ██████████ 100%  Sat 09:21
  credits  12.50

Command Code
  5h       █░░░░░░░░░   7%  21:23
  weekly   ███░░░░░░░  32%  Wed 18:51
  monthly  ██████░░░░  64%  24 Dec
  error: HTTP 401 from billing

`

describe("parseUsageOutput", () => {
  it("groups rows under each tool and keeps bars, percents, and details", () => {
    const sections = parseUsageOutput(SAMPLE)
    assert.deepEqual(
      sections.map((section) => section.name),
      ["Claude Code", "Codex", "Command Code"],
    )
    assert.deepEqual(sections[0].items[0], {
      kind: "row",
      label: "5h",
      bar: "░░░░░░░░░░",
      percent: 0,
      detail: "23:20",
    })
    assert.deepEqual(sections[0].items[1], {
      kind: "row",
      label: "weekly",
      bar: "██████████",
      percent: 99,
      detail: "Sat 01:00",
    })
    assert.equal(sections[1].items[2].kind, "info")
    assert.equal(sections[1].items[2].kind === "info" ? sections[1].items[2].text : "", "credits  12.50")
    assert.equal(sections[2].items[3].kind === "info" ? sections[2].items[3].error : false, true)
  })

  it("parses labels with spaces and full-width percentages", () => {
    const [section] = parseUsageOutput("Claude Code\n  sonnet wk ██████████ 100%  Sat 09:21\n")
    assert.deepEqual(section.items[0], {
      kind: "row",
      label: "sonnet wk",
      bar: "██████████",
      percent: 100,
      detail: "Sat 09:21",
    })
  })

  it("rejects unparseable output instead of dropping it", () => {
    assert.throws(() => parseUsageOutput(""), /no usage sections/)
    assert.throws(() => parseUsageOutput("  orphan row\n"), /before any tool name/)
    assert.throws(() => parseUsageOutput("Tool\n  bad row\n"), /was not understood/)
  })

  it("joins a multi-line error into one item", () => {
    const [section] = parseUsageOutput(
      'Claude Code\n  error: HTTP 429 from url: {\n  "error": {\n    "message": "Rate limited"\n  }\n}\n',
    )
    assert.deepEqual(section.items, [
      {
        kind: "info",
        text: 'error: HTTP 429 from url: { "error": { "message": "Rate limited" } }',
        error: true,
      },
    ])
  })
})

describe("severity", () => {
  it("colours by the same thresholds as the old usage widget", () => {
    assert.equal(severity(0), "success")
    assert.equal(severity(69), "success")
    assert.equal(severity(70), "warning")
    assert.equal(severity(89), "warning")
    assert.equal(severity(90), "error")
  })
})
