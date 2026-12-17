import assert from "node:assert/strict"
import { mkdtemp, mkdir, writeFile } from "node:fs/promises"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { describe, it } from "node:test"
import { loadTaste, tasteDirectories } from "./taste.ts"

async function fixture(): Promise<string> {
  const root = await mkdtemp(join(tmpdir(), "opencode-taste-"))
  const taste = join(root, ".commandcode", "taste")
  await mkdir(join(taste, "category"), { recursive: true })
  await writeFile(join(taste, "taste.md"), "# Taste\nSee [category/taste.md](category/taste.md)\n")
  await writeFile(join(taste, "category", "taste.md"), "# Taste\n\n## Testing\n\n- Rule one. Confidence: 0.8\n")
  await writeFile(join(taste, "notes.md"), "ignored\n")
  await mkdir(join(taste, "empty"), { recursive: true })
  await writeFile(join(taste, "empty", "taste.md"), "  \n")
  return root
}

describe("loadTaste", () => {
  it("loads every non-empty taste.md recursively, in path order", async () => {
    const root = await fixture()
    const loaded = await loadTaste([join(root, ".commandcode", "taste")])
    assert.match(loaded, /See \[category\/taste\.md\]/)
    assert.match(loaded, /Rule one\. Confidence: 0\.8/)
    assert.doesNotMatch(loaded, /ignored/)
  })

  it("combines global and project directories once each", async () => {
    const root = await fixture()
    const home = await mkdtemp(join(tmpdir(), "opencode-home-"))
    await mkdir(join(home, ".commandcode", "taste"), { recursive: true })
    await writeFile(join(home, ".commandcode", "taste", "taste.md"), "# Taste\n- Global rule. Confidence: 0.7\n")

    const directories = [...tasteDirectories(join(root), home), join(root, ".commandcode", "taste")]
    const loaded = await loadTaste(directories)
    assert.ok(loaded.indexOf("Global rule") < loaded.indexOf("Rule one"))
    assert.equal(loaded.match(/Rule one/g)?.length, 1)
  })

  it("returns an empty string when no taste directory exists", async () => {
    const root = await mkdtemp(join(tmpdir(), "opencode-empty-"))
    assert.equal(await loadTaste([join(root, ".commandcode", "taste")]), "")
  })
})
