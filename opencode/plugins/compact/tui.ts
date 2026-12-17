import { Plugin } from "@opencode/plugin/tui"

// Server plugin only. The native TUI scans every plugin directory for a TUI
// module, so an empty one keeps it from reporting the server plugin as skipped.
export default Plugin.define({
  id: "compact",
  setup() {},
})
