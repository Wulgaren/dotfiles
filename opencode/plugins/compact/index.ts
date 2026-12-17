import { Plugin } from "@opencode/plugin"

// OpenCode compacts at the model's window minus compaction.buffer (16k in
// opencode.json). Its window is the model's input limit capped at the context
// limit, so capping input at 236k here makes every model compact at ~220k.
// A model transform keeps the rest of each model's metadata intact.
const COMPACT_WINDOW = 236_000

export default Plugin.define({
  id: "compact",
  async setup(ctx) {
    await ctx.model.transform((models) => {
      for (const model of models.list()) {
        const cap = Math.min(COMPACT_WINDOW, model.limit.context)
        if (model.limit.input !== undefined && model.limit.input <= cap) continue
        models.update(model.providerID, model.id, (current) => {
          current.limit.input = cap
        })
      }
    })
  },
})
