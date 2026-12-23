# macos-disk-cleanup-skill

A safety-first macOS disk cleanup AI agent skill and shell toolkit using a strict **Green / Yellow / Red** tier model:
- **Green list** (auto-rebuilt pure caches such as Homebrew, npm, Go, Gradle, Xcode DerivedData, unavailable simulators): dry-run preview first, explicit `--yes` to clean.
- **Yellow list** (SDKs, NDKs, Docker images, inactive `node_modules`, Downloads installers): report only; wait for explicit confirmation.
- **Red list** (chat databases, browser profiles/cookies, `~/.ssh`, Keychains, user source/documents, system directories): never touched.

## Quick Start

```bash
# 1. Read-only scan
bash scripts/scan.sh

# 2. Dry-run preview of Green-list caches (deletes nothing)
bash scripts/clean_safe.sh

# 3. Clean Green-list caches explicitly
bash scripts/clean_safe.sh --yes
```

### Install as an AI Agent Skill

```bash
git clone https://github.com/kodaforge/macos-disk-cleanup-skill.git ~/.claude/skills/disk-cleanup
```

## License

MIT License — see [LICENSE](LICENSE).
