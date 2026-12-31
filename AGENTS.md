# AGENTS.md

The Readium Swift toolkit is used to develop reading apps for iOS, with support for EPUB, PDF, audiobooks and comics.

## Testing

- `scripts/test.sh` runs all tests
- `scripts/test.sh ReadiumSharedTests` runs only the tests for the ReadiumShared package

## Skills

- `skills/` holds the skills for the developers of reading apps. They are installed from `develop`, so a change is available as soon as it is merged.
- `.agents/skills/` holds the skills to maintain the toolkit. `.claude/skills` is a symlink to it. Set `internal: true` under `metadata` in the frontmatter of each one, otherwise `npx skills` offers it to app developers.
