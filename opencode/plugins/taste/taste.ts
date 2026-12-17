import { readdir, readFile } from "node:fs/promises"
import { join } from "node:path"

/** Directories whose taste.md files feed the session, global first then project. */
export function tasteDirectories(projectRoot: string, home: string): string[] {
  return [join(home, ".commandcode", "taste"), join(projectRoot, ".commandcode", "taste")]
}

/** Recursively collect taste.md files under one directory, sorted by path. */
async function tasteFiles(directory: string): Promise<string[]> {
  let entries
  try {
    entries = await readdir(directory, { withFileTypes: true })
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code === "ENOENT") return []
    throw error
  }

  const files: string[] = []
  for (const entry of entries.toSorted((left, right) => left.name.localeCompare(right.name))) {
    const path = join(directory, entry.name)
    if (entry.isDirectory()) {
      files.push(...(await tasteFiles(path)))
    } else if (entry.isFile() && entry.name === "taste.md") {
      files.push(path)
    }
  }
  return files
}

/** Join every non-empty taste.md under the given directories. */
export async function loadTaste(directories: readonly string[]): Promise<string> {
  const seen = new Set<string>()
  const parts: string[] = []

  for (const directory of directories) {
    if (seen.has(directory)) continue
    seen.add(directory)

    for (const file of await tasteFiles(directory)) {
      const content = (await readFile(file, "utf8")).trim()
      if (content !== "") parts.push(content)
    }
  }
  return parts.join("\n\n")
}
