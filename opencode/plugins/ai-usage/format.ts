// Parses the plain-text output of ~/Coding/ai-usage/ai-usage into sections and
// rows. Keep this file free of UI imports so node:test can exercise it.

export type UsageRow = {
  kind: "row"
  label: string
  bar: string
  percent: number
  detail: string
}

export type UsageInfo = {
  kind: "info"
  text: string
  error: boolean
}

export type UsageItem = UsageRow | UsageInfo

export type UsageSection = {
  name: string
  items: UsageItem[]
}

export type Severity = "success" | "warning" | "error"

const ROW = /^ {2}(.*?)([█░]+) +(\d+)% +(.*)$/

/** Parse ai-usage's output: tool sections separated by blank lines, then indented rows and notes. */
export function parseUsageOutput(stdout: string): UsageSection[] {
  const blocks: string[][] = []
  let block: string[] = []
  for (const line of stdout.split(/\r?\n/)) {
    if (line.trim() === "") {
      if (block.length > 0) {
        blocks.push(block)
        block = []
      }
      continue
    }
    block.push(line)
  }
  if (block.length > 0) blocks.push(block)

  if (blocks.length === 0) {
    throw new Error("ai-usage printed no usage sections")
  }

  return blocks.map((lines) => {
    const header = lines[0]
    if (/^\s/.test(header)) {
      throw new Error(`ai-usage output has an indented line before any tool name: ${header.trim()}`)
    }

    const section: UsageSection = { name: header.trim(), items: [] }
    for (const line of lines.slice(1)) {
      const row = ROW.exec(line)
      if (row !== null) {
        const label = row[1].trim()
        if (label === "") throw new Error(`ai-usage row has no label: ${line}`)
        const percent = Number(row[3])
        if (!Number.isFinite(percent)) throw new Error(`ai-usage row has an invalid percentage: ${line}`)
        section.items.push({ kind: "row", label, bar: row[2], percent, detail: row[4].trim() })
        continue
      }

      const text = line.trim()
      const last = section.items.at(-1)
      // An error prints its response body across several lines, some flush left.
      if (last?.kind === "info" && last.error) {
        last.text = `${last.text} ${text}`
        continue
      }
      if (!text.startsWith("error:") && !text.startsWith("credits")) {
        throw new Error(`ai-usage line was not understood: ${text}`)
      }
      section.items.push({ kind: "info", text, error: text.startsWith("error:") })
    }
    return section
  })
}

/** Color severity for a usage percentage. */
export function severity(percent: number): Severity {
  if (percent >= 90) return "error"
  if (percent >= 70) return "warning"
  return "success"
}
