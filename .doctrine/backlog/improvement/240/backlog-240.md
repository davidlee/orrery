# IMP-240: Search Firefox history from a separate Noctalia picker

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Agreed sketch

Super+k opens a separate config picker beside IMP-238. Opt rows into a
debounced query argument with latest-ticket replies and source ordering.
Search retained history (200 candidates, usual panel cut), first per URL.
Enter selects, Shift+Enter forces a new window. Verify the returned tagged
owner and seat after selection. No automatic retries or live reload.

## Implementation and checks

Orrery b3c01c2d and home c4052bdf. The installed CLI uses history-search
and history-select with --new-window. Luau suite and panel compile passed.
The helper returned an empty list for a live leading-hyphen probe. Mocked
snapshots covered missing, unique and ambiguous owners for both commands.
Pending live check after reload: Super+k, older query, Enter for an existing
tab, Shift+Enter for a new window, confirm Firefox focus in each case.
