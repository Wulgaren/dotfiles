// @ts-check
// The terminal title without the built-in "OC | " prefix. The TUI's own title
// writer is off in cli.json (`terminal.title`), so this plugin is the only
// writer; it polls the route and active session title instead of fighting it.
import { define, every } from "opencode:plugin"

const STAMP = "dddd-dd-ddTdd:dd:dd.dddZ"

/** @param {string} title */
function isFallback(title) {
  let stamp
  if (title.startsWith("New session - ")) stamp = title.slice("New session - ".length)
  else if (title.startsWith("Child session - ")) stamp = title.slice("Child session - ".length)
  else return false
  if (stamp.length !== STAMP.length) return false
  for (let i = 0; i < STAMP.length; i++) {
    const want = STAMP[i]
    const got = stamp[i]
    if (want === "d") {
      if (got < "0" || got > "9") return false
    } else if (got !== want) return false
  }
  return true
}

/** @param {string} title */
function short(title) {
  let count = 0
  let cut = ""
  for (const char of title) {
    if (count < 37) cut += char
    count++
  }
  return count > 40 ? cut + "\u2026" : title
}

/** @param {import("opencode:plugin").Read} read */
function currentTitle(read) {
  const route = read.route()
  if (route.type === "home") return "OpenCode"
  if (route.type === "plugin") return route.name
  const session = read.session(route.id)
  const title = session && session.info ? session.info.title : undefined
  if (!title || isFallback(title)) return "OpenCode"
  return short(title)
}

export default define((setup) => {
  /** @type {string | undefined} */
  let sent
  every(100, (host) => {
    const title = currentTitle(host)
    if (title !== sent) {
      sent = title
      host.setTitle(title)
    }
  })
})
