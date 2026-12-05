# Dotfiles

`AGENT.md` here is the global agent policy, linked into every agent's home config. This file covers work inside this repo.

- **Dotfile links.** Whatever belongs in the user's home is linked or copied by `link.sh` from `symlinks.txt`. Every file or directory added, renamed, or deleted here gets its `symlinks.txt` entry in the same change: `link` for files and dirs, `linkeach` for a directory whose children each need their own link, `copy` for templates, `note` for a manual step printed by sync. Extend `link.sh` only when a new entry kind is needed. Then run `./link.sh sync` and check the output, so the entry is proven before handoff.
