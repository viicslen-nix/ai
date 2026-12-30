---
description: Customize this project's GitHub comment rules in its `leaving-pr-comments.md` overrides.
disable-model-invocation: true
argument-hint: The rules to change, add or drop (e.g. "no attribution on issue bodies", "reply in Spanish").
---

Load the `leaving-pr-comments` skill for the default rules and the overrides format, then update this project's overrides with:

**$ARGUMENTS**

1. Read the project's `leaving-pr-comments.md`, found the way the skill describes. Create it there from the skill's format when it doesn't exist.
2. Record each requested change as one line under `## Decisions`. Name the default it replaces when the line doesn't read on its own.
3. Keep the file a list of deviations only:
   - replace an existing line on the same topic instead of adding a second one;
   - delete a line when the request puts that rule back to the skill's default;
   - when a request matches the default already, leave the file unchanged and say so.
4. When a request is ambiguous (what it covers, or whether it means this project only), ask before writing.

Change only that file. Comments already posted stay as they are.

If `$ARGUMENTS` is empty, show the current overrides (or say there are none) and ask what to change.
