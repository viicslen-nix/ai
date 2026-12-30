---
description: Write and open a pull request. Use whenever you create a PR, asked or as a step of other work, through any tool (gh, a host PR tool), and when you rewrite an existing PR's title or body. Applies the project's `file-pr.md` overrides.
---

# File PR Skill

## Project Overrides
The project's overrides live in `file-pr.md`, in the repository's agent directory: the first of `.ai/`, `.agents/`, then a harness directory (`.claude/`, `.opencode/`, `.cursor/`, `.codex/`, …) at the repository root that has files tracked in git, or a new `.ai/` when there is none. A `file-pr.md` that already exists in any of them is the one to use.

Read it when it exists. Its rules win over this skill, rule by rule; anything it leaves out falls back to the defaults below. When the user settles a PR rule for one project that differs from these defaults, record it there (create the file if needed):

```markdown
# File PR overrides

## Decisions
- CodeRabbit: request reviews.
- Merge Danger: only for one-way doors.
```

## Pre-Filing Checks
- Read the repo instructions and inspect `git status` first.
- Commit outstanding changes exactly like the **commit** skill: separate them into logical groups and commit each.
- Review the diff locally against `origin/<base>`, where `<base>` is the repo default branch (`gh repo view --json defaultBranchRef -q .defaultBranchRef.name`), to verify its contents match the original goal.
- Push the current branch.
- Check whether a pull request for this branch already exists. If one does, reuse it — update its title and body instead of opening another.

## PR Creation & Workflow
- Prefer `gh` for PR discovery and creation. Pass the body with `--body-file` so code fences and Mermaid survive shell quoting. If `gh pr create` fails on an exhausted GraphQL rate limit, open it through REST: `gh api repos/<owner>/<repo>/pulls -f title=... -f head=... -f base=... -F body=@<file>`.
- Before submitting, scan the title, body, quotes and attachments for secrets and private details.
- **Do not open draft pull requests.** Open real PRs so CI and automated checks run.
- If the user also requests to monitor or watch the pull request, continue directly with the **babysit-pr** skill.

## Requesting a CodeRabbit Review
CodeRabbit reviews most PRs on its own, so by default request nothing and leave it out of your reply. The rest of this section applies only when the project overrides turn requests on.

Each review spends a limited quota. After the PR exists, decide whether to request one with `gh pr comment <number> --body '@coderabbitai review'`.

Request it only when **both** hold:
- **Complete unit of work** — the change does what it set out to do; no known follow-up commits, stubs, or TODOs the author still plans to push before review.
- **Worth the quota** — non-trivial logic across several files or modules, roughly 150+ changed lines excluding lockfiles and generated code, or a Merge Danger that is a one-way door or has a wide blast radius.

Otherwise skip it and tell the user in one line that they can request one with `@coderabbitai review`. When reusing an existing PR that CodeRabbit has already reviewed, don't request another.

## Title Conventions
- Use conventional commit style: `type(scope): subject` (`!` after the scope for breaking changes).
- Write concise, human-readable titles that explain **why** the changes matter, following repository conventions.
- **Bad Title Example:** `feat(server): negotiate per message deflate on the websocket`.
- **Good Title Example:** `perf(server): cut websocket frame size by 70% with gzipping`.

## Body Template

```markdown
<one or two sentences: the problem, in the user's terms, then the fix>

## Summary

<diagram, diff-sketch, or tree>

## Evidence

<before / after>

## Queries   (only when the diff adds, changes or removes a database query)

<summary table, only with three or more queries>

### ![added](https://img.shields.io/badge/added-8250df) ![runs: daily per tenant](https://img.shields.io/badge/runs-daily%20per%20tenant-0969da) ![index: none](https://img.shields.io/badge/index-none-cf222e) ![EXPLAIN: not run](https://img.shields.io/badge/EXPLAIN-not%20run-8b949e)
<what it does, one line> — `<file:line>`
<sql or diff block>
<only what a badge can't say>
> [!WARNING]   (only for a red badge)
> <the risk, one line>

## Performance   (only when the diff changes runtime cost)

| Metric | Before | After | Change | Basis |
| --- | --- | --- | --- | --- |
> [!WARNING]   (only for a red row, or an estimate on a hot path)
> <the risk, one line>

## Merge Danger

**Door:** <one-way or two-way> — <optional: why>
**Blast Radius:** <one or two words> — <optional: what could break, for whom>

## Deployment / ## Runbook / ## Merge Checklist   (only when they apply)

---
Created with <model> in <harness>.
```

Skip preambles and keep prose brief. Use the repo's domain language — its `GLOSSARY.md` when one exists. Omit a section entirely when nothing belongs in it; never write "N/A". Summary, Evidence and Merge Danger are always present.

### Opening lines
- State the core problem as the user experienced it, then the fix in one sentence.
- **Do not lead with an implementation inventory** or a list of file changes.
  - **Bad:** `removed implicit workspace carryover from every new thread entry point...`.
  - **Good:** `my new work tree default was ignored when starting new threads on existing work trees...`.

### Summary
Show the change with the **smallest view that makes the key point clear**. Usually one, sometimes two; never all of them. Put each view next to the one line of text it supports, and keep only the calls, files, props, states and boundaries the reviewer needs.

| The point is… | Show it as |
| --- | --- |
| logic or an algorithm | pseudocode |
| runtime control flow | a call tree |
| UI structure | a component tree, with state and module boundaries that matter |
| file responsibility or a broad refactor | a shallow file tree with one-line `#` notes |
| interaction or data flow between parts | a Mermaid `sequenceDiagram` / `flowchart` |
| what changes in a shape that already exists | a `diff` block of that tree or pseudocode (`+`/`-` lines) |
| a mostly-new block the reviewer needs to see whole | the full code block |

A diff-sketch is usually the strongest choice for a modification. Match it to the topic, e.g. a call-tree change:

```diff
 submitForm
   createSession
     persistPrompt
+    expandSkillMention
     launchAgent
```

### Evidence
Concrete before/after proof that the change works. A diff with any visible effect requires screenshots; add the best other tier the environment allows:

- **S-tier — screenshots**, required whenever the change is visible (UI, layout, styling, copy, rendered output). Execution evidence goes beside them.
  - Capture "before" from the base branch (a worktree at `origin/<base>`) and "after" from this branch, at the same viewport, data and state. Pair them in a table with `Before` / `After` columns, cropped to what changed; add a full-page shot only when placement matters.
  - A fresh worktree has no dev server (in Laravel + Vite, no `public/hot`): start the project's own dev script (its T3 project script, else `package.json` `dev`, e.g. `bun run dev`) in each worktree you capture from.
  - The table holds real images only. Never fill a cell with a description of what a screenshot would show. If one side cannot be captured, leave it out; if neither can, drop the table, say why in one sentence, and tell the user the UI is unverified and the PR is not ready to merge.
  - For a multi-step flow or an interaction a still cannot show (animation, drag and drop, transitions, loading states), add a short trimmed GIF of the "after" flow when it communicates something the stills do not.
  - `gh` cannot upload attachments. Host images with `scripts/pr-asset FILE...` (beside this file): it commits them to the orphan `assets/pr-screenshots` branch without a checkout and prints the `https://github.com/<owner>/<repo>/raw/assets/pr-screenshots/<file>` URL to embed. Name files `<topic>-before.png` / `<topic>-after.png`; a same-named file is overwritten. If the push fails, tell the user which files to drag into the description.
- **A-tier — execution**: the exact test that failed before and passes now (named, with its assertion as pseudocode), or the command output before and after. Run it on both sides; don't claim a "before" you did not observe.

  ```markdown
  - **Before:** `saves twice → returns cached result` ✗ (wrote file twice)
    **After:** ✓
  ```

- Below that, say plainly what was verified and how (typecheck, manual check) and what was not.
- Proof is not coverage: a repro or temporary test you ran and removed proves the fix but stays out of the repo. When no permanent test cleared the repo's bar, write `Tests kept: none` and show the proof instead.

### Queries
List every database query the diff adds, changes or removes, so the reviewer can judge its performance. Include queries built through an ORM or query builder (Eloquent, ActiveRecord, Prisma, …), not just raw SQL.

Open each query with a level-3 heading made of four shields.io badges, then one line saying what it does and its call site (`file:line`), then the SQL. Below the SQL, keep only what a badge can't say, such as why a missing index is acceptable or what replaces a removed query. A query that only moves between files with identical SQL and frequency is not listed.

**Badges.** Build each as `![<label>: <value>](https://img.shields.io/badge/<label>-<value>-<hex>)`; the change badge has no label (`badge/added-8250df`). In the URL, encode spaces as `%20` and double a literal `-` as `--`. The alt text repeats the value, so the entry still reads in plain-text email and `gh pr view`.

| Badge | Value → colour |
| --- | --- |
| change | `added` (did not run before) `8250df` · `updated` (SQL, call site or frequency changes; say which) `24292f` · `removed` (no longer runs; name any replacement) `8b949e` |
| `runs` | `once` / `migration` `8b949e` · a job or schedule (`daily per tenant`, `per job`) `0969da` · `per request` `bf8700` · `per row` (an N+1) `cf222e` |
| `index` | the index name `2ea043` · `partial` (covers only leading columns) `bf8700` · `none` or `full scan` `cf222e` |
| `EXPLAIN` | the access type it showed (`range`, `eq_ref`) `2ea043` · `ALL` `cf222e` · `not run` `8b949e` |

Green, yellow and red are verdicts on cost, so the change badge never uses them: an added query is not good news by default.

A removed query takes only the change and `runs` badges; its indexes need no review.

**SQL.** Put it in a `sql` block, as the database receives it. For an ORM or query-builder query (Eloquent, ActiveRecord, Prisma, …), write out the SQL it generates (for example with `toRawSql()`); never paste only the ORM code. For an updated query, use a `diff` block of the old and new SQL. Run `EXPLAIN` when a realistic database is reachable.

**Warnings.** Every red badge, and any unbounded result set or lock-heavy write, gets a `> [!WARNING]` alert under that entry stating the risk in one line, and a performance-risk line in Merge Danger.

**Summary table.** With three or more queries, open the section with one row per query, in entry order, so the reviewer sees every red badge before reading any SQL:

```markdown
| | Query | Runs | Index | EXPLAIN |
| --- | --- | --- | --- | --- |
| ![added](https://img.shields.io/badge/added-8250df) | prune legacy notifications | ![runs: daily per tenant](https://img.shields.io/badge/runs-daily%20per%20tenant-0969da) | ![index: none](https://img.shields.io/badge/index-none-cf222e) | ![EXPLAIN: not run](https://img.shields.io/badge/EXPLAIN-not%20run-8b949e) |
```

### Performance
Show the reviewer what the change costs at runtime, so they don't have to infer it. Include it whenever the diff changes work on a path that runs often or at scale: algorithmic complexity, work per request, render or loop iteration, network calls or payload size, memory, bundle or binary size, startup time, caching, concurrency or locking. Database queries belong in Queries; mention them here only for their net effect on a metric below.

For each implication:
- **Where and how often**: the code (`file:line`) and when it runs: per request, per keystroke, per row, once at boot.
- **Direction and size**, measured when the environment allows: a benchmark, profiler, bundle analyzer or timed command, run on both `origin/<base>` and this branch with the same input. Name the command and environment below the table. When you cannot measure, give an **estimate** with its reasoning (e.g. `O(n) → O(n log n) in the number of listings, n ≤ 10k`).
- **Trade-offs**: a gain paid for elsewhere (memory for speed, a cache that can go stale, a slower cold start) gets its own row, so the cost shows in red beside the gain.

Each row of the `Metric | Before | After | Change | Basis` table ends in two shields.io badges, built like the Queries badges but with no label:

| Column | Value → colour |
| --- | --- |
| Change | `faster` / `smaller` `2ea043` · `slower` / `larger` `cf222e` · `neutral` `8b949e` |
| Basis | `measured` `0969da` · `estimate` `8b949e` |

```markdown
| p95 import time | 41 s | 3.2 s | ![faster](https://img.shields.io/badge/faster-2ea043) | ![measured](https://img.shields.io/badge/measured-0969da) |
| peak memory | 180 MB | ~260 MB | ![larger](https://img.shields.io/badge/larger-cf222e) | ![estimate](https://img.shields.io/badge/estimate-8b949e) |
```

A red row, or an estimate on a hot path, gets a `> [!WARNING]` alert under the table stating the risk in one line, and a performance-risk line in Merge Danger.

### Merge Danger
- **Door:** a **two-way door** is cheap to walk back (revert the commit, flip a flag). A **one-way door** is not: destructive migrations, data deletion or rewrites, published API/schema changes consumers adopt, sent emails or webhooks, irreversible infra. Say which, and why if it isn't obvious.
- **Blast Radius:** who and what is affected if it's wrong — one or two words (e.g. `internal-only`, `checkout`, `all tenants`), then the plausible failure modes: layout shift, mobile breakage, broken consumers, performance, permissions, cost. Consider all of them; list only the real ones.

### Attribution
End the body with `Created with <model> in <harness>.`, naming every model that wrote part of the change, subagents included. Use the human-readable model name the harness, runtime info or model catalog reports, verbatim, even when it is newer than your training data or unfamiliar. Write the harness name alone only when the harness exposes no model identity.

## Deployment & Runbook Sections
Tell whoever merges and ships the PR what they have to *do*, not just what changed. Read the diff for anything that does not take effect by deploying the code alone: migrations, backfills, artisan/rake/manage commands, cache or search-index rebuilds, feature flags, new env vars or secrets, config changes, new infrastructure (queues, buckets, topics, tables, DNS, IAM), cron or worker changes, and dependency order between services or repos. These items are usually what makes a door one-way — keep Merge Danger consistent with them.

- **`## Deployment`** — infrastructure and configuration that must exist before or alongside the deploy, e.g. "create the `orders-export` SQS queue and grant the worker role `sqs:SendMessage` before deploying", new env vars with where their values come from, or "deploy `api` before `web`".
- **`## Runbook`** — commands that must be run by hand after deployment, as copy-pasteable code blocks with the environment they run in, whether they are idempotent, how to verify they worked, and how to roll them back.
- **`## Merge Checklist`** — ordered steps grouped by phase:
  - **Before merging** — prerequisites such as provisioning, secrets, a dependent PR landing first, or a heads-up to another team.
  - **While merging** — anything time-sensitive during merge/deploy, such as merge order, a maintenance window, pausing workers, or toggling a flag.
  - **After merging** — the runbook commands, smoke checks, what to monitor, and follow-up cleanup (removing a flag, dropping an old column).
- Only include phases that have real steps. A PR that ships with a plain deploy needs none of these sections.
- When unsure whether something needs a manual step, state the assumption in the section rather than leaving it out.
