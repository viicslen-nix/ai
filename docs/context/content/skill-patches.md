# CONTEXT

Local deltas applied to upstream skills by `patchSkill`, one file per skill.
Each is a list of `{from; to;}` spans rewritten into the upstream `SKILL.md`.

## grilling.nix

A local delta on `github:mattpocock/skills` — `skills/productivity/grilling`.

Upstream has the agent print numbered questions as prose and wait for the user
to type answers back. Every harness we run it in has an interactive question
tool instead, so the round goes through that and the prose block is kept as the
documented fallback. The tool's terse fields invite context-free questions, so
the patch requires each question and option to carry its stakes.

## implement.nix

A local delta on `github:mattpocock/skills` — the `implement` skill.

Upstream ends every task with a run of the full test suite. Here that suite is
too slow to run once per task, and CI runs it on every push anyway, so the
patch keeps the regular typechecks and single-file test runs and drops the
end-of-task full run.

## wayfinder.nix

A local delta on `github:mattpocock/skills` — `skills/engineering/wayfinder`.

Upstream tickets hold only the question, so a later session resolving one can't
say why it matters or what an answer changes. The patch adds Why now / What it
changes / Unblocks sections to the ticket body and a prose briefing before the
first question of a HITL ticket.

The `from` anchors are plain ASCII spans that have survived every upstream
reword so far. `patchSkill` asserts they still exist, so a reword breaks the
build rather than silently reverting grilling to vanilla. Paragraphs in `to`
are single unwrapped lines, to match the surrounding upstream prose.

## full-stop.nix

A local delta on `github:t3dotgg/tstack` — `skills/full-stop`.

Upstream triggers on the phrase "full stop", even a closing "Full stop." used
for emphasis. Here "full stop" means stop all work at once, so the patch strips
the trigger phrase and `skillRenames` installs the skill as
`merge-ready`. It also absorbed the local `pr-loop` skill (file-pr then
babysit-pr, no merge), so its description carries that trigger too. `patchSkill` returns only `SKILL.md`, which drops the
upstream `agents/openai.yaml` (Codex display metadata that still names
`$full-stop`).

## full-send.nix

A local delta on `github:t3dotgg/tstack` — `skills/full-send`.

"Full send" read as childish, so the trigger phrase becomes "ship it" and
`skillRenames` installs the skill as `ship-it`.

## catch-up.nix

A local delta on `github:t3dotgg/tstack` — `skills/catch-up`.

Upstream ends a DROP by settling its own thread with `t3_thread_organize`.
Here the user settles threads themselves, so the patch drops the settle step
and leaves only the receipt.

## council.nix

A local delta on `github:t3dotgg/tstack` — `skills/council`.

Upstream names "Gemini Pro" only as an example, so the agent grabbed whatever
Gemini model T3 listed first — including Gemini 4 Argon under the Claude
provider, a proxied alias that doesn't run on the user's Google account. The
patch pins the Gemini member to the Antigravity provider and has it pick the
strongest Gemini that account offers, so the choice follows the account instead
of a hard-coded id. Argon itself is real: Google's Gemini 4 flagships (Argon on
AI Pro, Carbon on Ultra) dropped the "Pro" name, so the patch defines flagship
tier by name, not by the word Pro. The account here is on AI Plus, which offers
only Flash models, so a council of Opus, Sol and Muse made a below-flagship
Gemini advisory: one first-round pass plus targeted re-checks, never gating the
stop. Opus and Sol are then the only required members, which replaces upstream's
"three providers" rule. Upgrading to AI Pro would restore a blocking Gemini seat.

Upstream's own reviews (lust-lang) use Muse Wonder Full beside Sol, but Full
needs Meta's Power or Maximum plan and the account here is on Everyday, which
offers plain Wonder at 10–50 prompts per five hours. A council of Opus, Sol and
Gemini agreed on plain Wonder as an advisory member for the same reason: a
quota-bound, weaker member that can veto stalls the "all satisfied" loop. T3's own Muse provider is disabled; Muse is reached
through the CLIProxyAPI `proxy-meta/*` models in OpenCode. Contributor variants
are excluded because they let Meta train on the code.

## leaving-pr-comments.nix

A local delta on `github:t3dotgg/tstack` — `skills/leaving-pr-comments`.

Upstream opens every comment with the attribution note; here the reply comes
first and the note closes it. Upstream also allows "the user's name or GitHub login", so
agents alternated between the git author name and the login; the patch fixes
the form to `<name> (@<login>)` from one `gh api user` call.

Upstream has one fixed wording, "responding on behalf of", and never mentions
issue bodies, so issues we opened claimed to be responding to someone. The
patch picks the verb by what the text is (responding, commenting, writing).
babysit-pr's `pr-watch` recognises our own comments by the note's
`🤖 **… on behalf of` line, whatever the verb, so a rewording has to keep that
shape or change the script with it.

Projects override this skill, `ui-copy` and `file-pr` in a `<skill>.md` inside
the repo's agent directory; each has a `<skill>-customize` command that edits
the file. The lookup order (`.ai`, `.agents`, then a harness directory) is
repeated in all three skills, so change it in all three. Only directories with
tracked files count: harnesses leave untracked `.cursor/` or `.codex/`
directories behind, and an override written there never reaches a worktree.
`patchSkill` drops
the upstream `agents/openai.yaml`, as with `full-stop.nix`.
