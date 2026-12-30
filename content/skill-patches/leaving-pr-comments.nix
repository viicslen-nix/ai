[
  {
    from = "description: Use whenever leaving comments on GitHub.";
    to = "description: Attribution and style for text posted to GitHub on the user's behalf. Use whenever you post a comment, review or review-thread reply, or write an issue body. Applies the project's `leaving-pr-comments.md` overrides.";
  }
  {
    from = "Prefix every agent-authored comment";
    to = ''
      The project's overrides live in `leaving-pr-comments.md`, in the repository's agent directory: the first of `.ai/`, `.agents/`, then a harness directory (`.claude/`, `.opencode/`, `.cursor/`, `.codex/`, …) at the repository root that has files tracked in git, or a new `.ai/` when there is none. A `leaving-pr-comments.md` that already exists in any of them is the one to use.

      Read it when it exists. Its rules win over this skill, rule by rule; anything it leaves out falls back to the defaults below. When the user settles a commenting rule for one project that differs from these defaults, record it there (create the file if needed):

      ```md
      # GitHub comment overrides

      ## Decisions
      - Issue bodies carry no attribution note.
      ```

      End every agent-authored comment or issue body'';
  }
  {
    from = "```md\n> [!NOTE]";
    to = "```md\nActual text ends here.\n\n> [!NOTE]";
  }
  # pr-watch (babysit-pr) skips our own comments by "🤖 **… on behalf of": keep that shape.
  {
    from = "responding on behalf of <user>**";
    to = "<verb> on behalf of <user>**";
  }
  {
    from = "\n\nActual comment starts here.\n```";
    to = ''

      ```

      Pick `<verb>` by what the text is:

      - `responding`: a reply to someone's comment, review or finding.
      - `commenting`: any other comment or review.
      - `writing`: the body of an issue.'';
  }
  {
    from = "user's name or GitHub\nlogin.";
    to = "user as `<name> (@<login>)`, both read from\n`gh api user -q '.name + \" (@\" + .login + \")\"'`, or `@<login>` alone when the\nprofile has no name. Never use the git author name. The comment posts as the\nuser, so the mention notifies no one.";
  }
  {
    from = "heading, signature footer, or a second attribution.";
    to = "heading, or a second attribution.";
  }
  {
    from = "Apply this format to top-level PR comments,";
    to = "Apply this format to issue bodies, top-level PR and issue comments,";
  }
  {
    from = "Do not add it to PR descriptions,";
    to = "Do not add it to PR descriptions (`file-pr` gives them their own attribution line),";
  }
]
