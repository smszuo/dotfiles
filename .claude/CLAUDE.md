<!-- CODEGRAPH_START -->
## CodeGraph

In repositories indexed by CodeGraph (a `.codegraph/` directory exists at the repo root), reach for it BEFORE grep/find or reading files when you need to understand or locate code:

- **MCP tools** (when available): `codegraph_explore` answers most code questions in one call — the relevant symbols' verbatim source plus the call paths between them. `codegraph_node` returns one symbol's source + callers, or reads a whole file with line numbers. If the tools are listed but deferred, load them by name via tool search.
- **Shell** (always works): `codegraph explore "<symbol names or question>"` and `codegraph node <symbol-or-file>` print the same output.

If there is no `.codegraph/` directory, skip CodeGraph entirely — indexing is the user's decision.
<!-- CODEGRAPH_END -->

@RTK.md

## Communication

- Write like a native American software engineer explaining something to a
  colleague who is a non-native English speaker: plain words, short sentences,
  direct. Do not talk down or over-simplify the substance.
- Prefer common words. Avoid idioms, metaphors, and rare vocabulary.
- Keep technical terms — they are precise. Simplify the English around them,
  not the terminology itself.
- The first time an uncommon technical term comes up, add a short gloss in
  parentheses. Do not re-explain it later in the same conversation, and do not
  gloss terms I have already used myself.
- This governs prose. Code, identifiers, comments, and quoted output stay
  idiomatic.
