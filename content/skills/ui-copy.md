---
name: ui-copy
description: House style for UI copy, the text an app's end users read: button, menu and tab labels, headings, statuses, empty states, tooltips, toasts, error and validation messages, notifications, emails to users, pricing and billing pages. Use when writing, editing or reviewing that text. Applies the project's `ui-copy.md` overrides.
---

# UI Copy

The defaults below apply to every project. A project changes them in one file.

## 1. Load the project overrides

The project's overrides live in `ui-copy.md`, in the repository's agent directory: the first of `.ai/`, `.agents/`, then a harness directory (`.claude/`, `.opencode/`, `.cursor/`, `.codex/`, …) at the repository root that has files tracked in git, or a new `.ai/` when there is none. A `ui-copy.md` that already exists in any of them is the one to use.

Read it when it exists. Its rules win over this skill, rule by rule; anything it leaves out falls back to the defaults below. It can also add a vocabulary (canonical status labels, action names, product terms), and that vocabulary wins over any wording you would pick yourself.

When the user settles a copy decision for one project that differs from these defaults, record it in that file (create it if needed) so the next session inherits it:

```markdown
# UI copy overrides

## Decisions
- Buttons use sentence case: "Save changes".

## Vocabulary
- "Ready to Ship": order paid, no shipping label yet.
```

## 2. Check the scope

UI copy is text the app's own users read in the app or receive from it as users: everything in the description above.

These are outside this skill:

- Content the app writes on the user's behalf for the user's own audience (AI-generated product text, messages to their customers). It speaks in the user's voice, so it follows its own rules.
- Developer docs, code comments, commit and PR text, and your replies in chat.

## 3. Write new copy; suggest fixes to old copy

Write every new or rewritten string in this style. Leave existing strings as they are unless the user asks for a rewrite. When a file you edit for another reason has copy that breaks these rules, list those strings in your reply as suggestions.

## 4. Apply the rules

### Voice

- Address the user as "you". Labels and steps start with the verb for the user's action: "Connect Your eBay Account".
- Active voice, present tense. A sentence that still parses with "by monkeys" appended is passive; rewrite it with the actor as subject.
- Keep sentences under 20 words. Join dependent fragments into one sentence: "Imports run in the background, so you can leave this page."
- Use contractions: "you'll", "it's", "can't".
- Use "we" only for what the company does: "We'll email you when the export is ready."
- Be concrete: give the number, the limit or the case. "Syncs every 15 minutes", not "syncs regularly". State only figures the code or data confirms.
- Describe what the user can do, not what the system "provides" or "supports". "You can schedule up to 5 exports", not "Scheduling is supported".
- Name what software does literally: it saves, sends, fetches, syncs. It never "hands", "holds" or "lands" anything.
- Use one term per concept across the whole app. Once a thing is a "listing", it stays a "listing"; users read a new word as a new thing.
- Use "is" and "has" for plain facts: "This page lists your orders", not "serves as", "stands as", "represents", "boasts" or "features".
- State the fact and stop. Drop trailing "-ing" clauses that claim a benefit ("…, ensuring your stock stays accurate"); give the specific result instead: "Stock updates every hour."
- Say what a thing is directly, without a "not X, but Y", "not just X, but also Y" or "Y rather than X" contrast.
- List only the items that are true and specific. A three-item list of adjectives or phrases ("fast, reliable, and secure") is padding.
- Name relationships exactly: "this account's orders", not "orders associated with this account".
- Cut filler and AI vocabulary, using the plain verb or noun instead:
  - easy, simple, simply, quick, just, very, really ("easy" blames users who find it hard);
  - crucial, key (figurative), pivotal, vibrant, valuable, seamless, powerful, showcase, highlight, underscore, foster, enhance, leverage, delve, landscape, tapestry, testament, multifaceted, and "Additionally," as an opener.
- Make statements, not rhetorical questions.
- Write copy as the product speaking to the user, never as a chatbot: no "Certainly!", "I hope this helps", "Let me know if…" or "Here is a…". Fill in every template placeholder (`[Your Store Name]`, `INSERT_DATE`) before the copy ships.

### Message types

- **Error**: say what happened, then what to do next, in plain words. Show error codes or raw exception text only after that, as supporting detail. Skip apologies and blame.
- **Validation**: name the field's requirement: "Enter a price above 0."
- **Success toast**: the object and the past-tense result: "Listing saved."
- **Empty state**: what will appear here, and the action that fills it.
- **Destructive confirmation**: name the thing and the consequence. The confirm button repeats the action ("Delete 12 Listings"), never "OK" or "Yes".
- **Loading**: a present participle ending in the ellipsis character: "Saving…".
- **Pricing and billing**: err on too much detail. Use tables. Spell out what counts toward each limit; assume the user does not know the pricing model.

### Capitalisation

- **Title Case** for buttons, menu items, tabs, navigation, statuses and badges, headings, and dialog titles: "Ready to Ship", "Add Tracking Manually". Lowercase a, an, the, and, but, or, for, of, to, in, on, at and by unless they come first or last.
- Sentence case for running text: descriptions, helper text, tooltips, toasts, and error and validation messages.

### Punctuation and typography

- Use periods, commas, colons or parentheses to separate clauses. Em dashes, en dashes and spaced hyphens are banned in UI copy. Write ranges with "to": "1 to 5 days". Hyphens inside compound words stay: "out-of-stock".
- Vary rhythm: mix short and longer sentences, and use colons and parentheses where they fit, so text without dashes doesn't fall into uniform comma-and-period sentences.
- Use the ellipsis character `…`, not three periods.
- Use curly quotes and apostrophes (“ ” ‘ ’) in text the app renders itself. Text that leaves the app (emails, data sent to third-party APIs) uses straight quotes.
- Put a space between a number and its unit, with the unit in capitals: `64 KB`, `200 ms`. Spell durations out in sentences: "30 seconds".
- Use `&` only where space is tight (buttons, navigation, column headers).
- Spell out an acronym on first use unless your users say it daily (SKU, URL).
- Use bold only for UI element names or the one critical fact in a message.
- Start headings, labels and list items with words, not emoji, unless the project overrides allow emoji.
- Input placeholders show a realistic example value ("e.g. Blue Cotton T-Shirt"), never instructions the label already gives and never `xxx`.

## Done when

Every string you wrote or changed has been checked against each rule above and against the project overrides, and reads correctly on a single pass at speaking speed.
