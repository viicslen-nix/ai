# Strips the "full stop" trigger phrase; installed as `merge-ready`.
[
  {
    from = ''description: Trigger this if the user says 'full stop', even as a closing "Full stop." that reads like emphasis.'';
    to = "description: Use when the user asks to prepare the current branch for review and drive its PR to green, or for ship-it's end-to-end PR work but wants to merge the PR themselves.";
  }
  {
    from = "# Full Stop";
    to = "# Merge Ready";
  }
]
