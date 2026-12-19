/** @jsxImportSource @opentui/solid */
import { spawn } from "node:child_process"
import { homedir } from "node:os"
import { join } from "node:path"
import { For, type JSX } from "solid-js"
import { Plugin } from "@opencode/plugin/tui"
import {
  parseUsageOutput,
  severity,
  type Severity,
  type UsageItem,
  type UsageRow,
  type UsageSection,
} from "./format.ts"

const REFRESH_MS = 180_000
const TIMEOUT_MS = 60_000

const SCRIPT = process.env.AI_USAGE_SCRIPT ?? join(homedir(), "Coding", "ai-usage", "ai-usage")
const PYTHON = process.env.AI_USAGE_PYTHON ?? (process.platform === "win32" ? "python" : undefined)

type Theme = Plugin.Context["theme"]
type Keymap = Pick<Plugin.Context["keymap"], "layer">

type WidgetState =
  | { status: "loading" }
  | { status: "ok"; sections: UsageSection[] }
  | { status: "error"; error: string; sections?: UsageSection[] }

/** Run ai-usage once and return its stdout. Partial output with exit 1 still renders. */
function runUsage(): Promise<string> {
  return new Promise((resolvePromise, reject) => {
    const command = PYTHON ?? SCRIPT
    const args = PYTHON === undefined ? [] : [SCRIPT]
    const child = spawn(command, args, { stdio: ["ignore", "pipe", "pipe"], windowsHide: true })
    let stdout = ""
    let stderr = ""
    let settled = false

    const finish = (action: () => void) => {
      if (settled) return
      settled = true
      clearTimeout(timer)
      action()
    }
    const timer = setTimeout(() => {
      child.kill()
      finish(() => reject(new Error(`ai-usage did not finish within ${TIMEOUT_MS / 1000}s`)))
    }, TIMEOUT_MS)

    child.stdout.setEncoding("utf8").on("data", (chunk: string) => {
      stdout += chunk
    })
    child.stderr.setEncoding("utf8").on("data", (chunk: string) => {
      stderr += chunk
    })
    child.on("error", (error) => {
      finish(() => reject(new Error(`Could not run ${SCRIPT}: ${error.message}`)))
    })
    child.on("close", (code) => {
      finish(() => {
        if (stdout.trim() !== "") {
          resolvePromise(stdout)
        } else {
          reject(new Error(stderr.trim() || `ai-usage exited with code ${code ?? "null"}`))
        }
      })
    })
  })
}

/**
 * Registers the refresh command. `keymap.layer` must be called from inside the
 * TUI component tree, so it lives on an `app`-slot claim that stays mounted for
 * the whole TUI lifetime.
 */
function CommandHost(props: { keymap: Keymap; refresh: () => void }): JSX.Element {
  props.keymap.layer(() => ({
    mode: "global",
    commands: [
      {
        id: "ai-usage.refresh",
        title: "Refresh ai-usage",
        group: "Usage",
        palette: true,
        run: () => props.refresh(),
      },
    ],
  }))
  return <box />
}

function levelColor(theme: Theme, percent: number | undefined): string {
  if (percent === undefined) return theme.text.muted
  return theme.text.feedback[severity(percent)].base
}

function worstPercent(section: UsageSection): number | undefined {
  const percents = section.items
    .filter((item): item is UsageRow => item.kind === "row")
    .map((item) => item.percent)
  return percents.length > 0 ? Math.max(...percents) : undefined
}

function ItemRow(props: { item: UsageItem; theme: Theme }): JSX.Element {
  const theme = props.theme
  const item = props.item

  if (item.kind === "info") {
    return (
      <text fg={item.error ? theme.text.feedback.error.base : theme.text.muted} wrapMode="none">
        {item.text}
      </text>
    )
  }

  const percent = Math.round(item.percent)
  const color = levelColor(theme, percent)

  return (
    <box flexDirection="row" gap={1}>
      <text fg={theme.text.muted} width={9} wrapMode="none">
        {item.label}
      </text>
      <text fg={color} width={10} wrapMode="none">
        {item.bar}
      </text>
      <text fg={color} width={4} wrapMode="none">
        {`${percent}%`}
      </text>
      <text fg={theme.text.muted} wrapMode="none">
        {item.detail}
      </text>
    </box>
  )
}

function Section(props: { section: UsageSection; theme: Theme }): JSX.Element {
  const theme = props.theme
  const section = props.section
  const dotColor = levelColor(theme, worstPercent(section))

  return (
    <box>
      <box flexDirection="row" gap={1}>
        <text fg={dotColor}>●</text>
        <text fg={theme.text.base}>
          <b>{section.name}</b>
        </text>
      </box>
      <For each={section.items}>{(item) => <ItemRow item={item} theme={theme} />}</For>
    </box>
  )
}

/**
 * Sidebar widget. Deliberately stateless: every value comes from one immutable
 * snapshot taken at mount time, because the packaged CLI repaints a plugin's
 * initial frame but not later signal updates (anomalyco/opencode#39986).
 * `setup` remounts the slot with a fresh snapshot when data changes, which is
 * a fresh initial paint.
 */
function UsageWidget(props: { state: WidgetState; theme: Theme }): JSX.Element {
  const theme = props.theme
  const state = props.state
  const sections = state.status === "ok" || state.status === "error" ? state.sections : undefined
  const statusLine = state.status === "loading" ? "Loading…" : state.status === "error" ? state.error : ""
  const statusColor = state.status === "error" ? theme.text.feedback.error.base : theme.text.muted

  return (
    <box>
      <box gap={1}>
        <For each={sections ?? []}>{(section) => <Section section={section} theme={theme} />}</For>
      </box>
      {statusLine !== "" ? (
        <text fg={statusColor} wrapMode="none">
          {statusLine}
        </text>
      ) : null}
    </box>
  )
}

export default Plugin.define({
  id: "ai-usage",
  setup: (ctx) => {
    let last: WidgetState = { status: "loading" }
    let disposeWidget: (() => void) | null = null

    function paint(): void {
      disposeWidget?.()
      disposeWidget = null
      const snapshot = last
      disposeWidget = ctx.ui.slot({
        append: "sidebar.content",
        render: () => <UsageWidget state={snapshot} theme={ctx.theme} />,
      })
    }

    // Guards against out-of-order results: a slow fetch finishing after a newer
    // one, or after cleanup, is discarded.
    let generation = 0
    let announced: string | null = null

    async function refresh(): Promise<void> {
      const current = ++generation
      let next: WidgetState

      try {
        const sections = parseUsageOutput(await runUsage())
        if (current !== generation) return
        announced = null
        next = { status: "ok", sections }
      } catch (error) {
        if (current !== generation) return
        const message = error instanceof Error ? error.message : String(error)
        if (announced !== message) {
          announced = message
          ctx.ui.toast.show({ variant: "error", title: "ai-usage", message, duration: 6000 })
        }
        const sections = last.status === "ok" || last.status === "error" ? last.sections : undefined
        next = { status: "error", error: message, sections }
      }

      if (current !== generation) return
      last = next
      paint()
    }

    const disposeCommands = ctx.ui.slot({
      append: "app",
      render: () => <CommandHost keymap={ctx.keymap} refresh={() => void refresh()} />,
    })

    paint()
    void refresh()
    const timer = setInterval(() => void refresh(), REFRESH_MS)

    return () => {
      generation++
      clearInterval(timer)
      disposeWidget?.()
      disposeCommands()
    }
  },
})
