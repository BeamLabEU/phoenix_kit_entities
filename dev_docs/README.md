# dev_docs

Notes for people and agents working on this repository: reviews, handoffs,
audits, guides. Nothing here is published: the Hex package is `files:` in
`mix.exs` (`lib priv .formatter.exs mix.exs README.md CHANGELOG.md LICENSE`).
The layout follows core's (`phoenix_kit/dev_docs/README.md`); the rules are in
`AGENTS.md` → "dev_docs".

## Where a document goes

| Folder | What | Name |
|--------|------|------|
| `pull_requests/` | One folder per pull request, and nothing else. The only folder with a year level. | `{year}/{pr_number}-{slug}/{AGENT}_REVIEW.md` |
| `release_reviews/` | A review of everything since the last release, made before the next one. | `{version}/{AGENT}_REVIEW.md` |
| `reviews/` | Every other review: direct commits, a batch of merges, a topic, a week. | `{YYYY-MM-DD}-{topic}/{AGENT}_REVIEW.md` |
| `handoffs/` | A note for whoever picks the work up next: a session handoff, a bug report or a spec sent by a host application or a module. | `{YYYY-MM-DD}-{topic}.md` |
| `plans/` | The design of a change, written before or during it. | `{YYYY-MM-DD}-{topic}.md` |
| `investigations/` | The diagnosis of one bug or failure mode. | `{YYYY-MM-DD}-{topic}.md` |
| `audits/` | A pattern checked across the whole codebase at one date (quality sweeps). A sweep with evidence files is a folder. | `{YYYY-MM-DD}-{topic}-audit.md` or `{YYYY-MM-DD}-{topic}/` |
| `guides/` | How a part of the module works, for contributors. `AGENTS.md` links to them. | `{YYYY-MM-DD}-{topic}.md` |

Folders are created when their first document is written.

## Reviews

- **Each agent writes its own file** (`CLAUDE_REVIEW.md`, `CODEX_REVIEW.md`,
  `GEMINI_REVIEW.md`, …) and never edits another agent's. Agents reviewing the
  same thing share the folder. `FOLLOW_UP.md` beside the reviews records how
  each finding was resolved.
- **A release review** is filed under the version it is for:
  `release_reviews/0.10.0/`. When the same agent reviews the same release a
  second time, the later file carries the date: `CODEX_REVIEW_2026-11-21.md`.
- **A review with no release and no single PR** is filed by the day of the
  review: `reviews/2026-07-29-multilang-data-form-flattening/`.
- **A review of several PRs at once** writes one file per PR under
  `pull_requests/`, and its summary under `reviews/`.
- Severities: `BUG - CRITICAL/HIGH/MEDIUM`, `IMPROVEMENT - HIGH/MEDIUM`,
  `NITPICK`.
