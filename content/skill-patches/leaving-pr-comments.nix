[
  {
    from = "Prefix every agent-authored comment";
    to = "End every agent-authored comment";
  }
  {
    from = "```md\n> [!NOTE]";
    to = "```md\nActual comment ends here.\n\n> [!NOTE]";
  }
  {
    from = "\n\nActual comment starts here.\n```";
    to = "\n```";
  }
  {
    from = "user's name or GitHub\nlogin.";
    to = "user as `<name> (@<login>)`, both read from\n`gh api user -q '.name + \" (@\" + .login + \")\"'`, or `@<login>` alone when the\nprofile has no name. Never use the git author name. The comment posts as the\nuser, so the mention notifies no one.";
  }
  {
    from = "heading, signature footer, or a second attribution.";
    to = "heading, or a second attribution.";
  }
]
