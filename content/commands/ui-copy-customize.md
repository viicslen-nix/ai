---
description: Customize this project's UI copy rules in its `ui-copy.md` overrides.
disable-model-invocation: true
argument-hint: The rules to change, add or drop (e.g. "buttons use sentence case", "call orders 'sales'").
---

Load the `ui-copy` skill for the default rules and the overrides format, then update this project's overrides with:

**$ARGUMENTS**

1. Read the project's `ui-copy.md`, found the way the skill describes. Create it there from the skill's format when it doesn't exist.
2. Record each requested change as one line under `## Decisions` (a rule) or `## Vocabulary` (a canonical term and its meaning). Name the default it replaces, so the line reads on its own: "Buttons use sentence case, not Title Case: "Save changes"."
3. Keep the file a list of deviations only:
   - replace an existing line on the same topic instead of adding a second one;
   - delete a line when the request puts that rule back to the skill's default;
   - when a request matches the default already, leave the file unchanged and say so.
4. When a request is ambiguous (which elements it covers, or whether it means this project only), ask before writing.

Change only that file. Existing app copy stays as it is unless I ask for a rewrite.

If `$ARGUMENTS` is empty, show the current overrides (or say there are none) and ask what to change.
