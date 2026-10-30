# TimestampSync — archive

Related material that is not directly operational: session exports,
history and other reference files kept for the record. Nothing here is
needed to run the script.

## Before making the repository public

Files in this folder may contain private information. Review them before
changing the repository's visibility to public.

- `session-export-*.zip` holds the full transcript of a Claude session
  (`transcript.jsonl`, `metadata.json`, etc.). It can include local paths,
  user and machine names, account details and anything else typed or
  pasted during the conversation.

Remove or redact anything sensitive first. Deleting a file in a new commit
does not remove it from the git history; if something sensitive was already
committed, rewrite the history (for example with `git filter-repo`) before
going public.
