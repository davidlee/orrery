# IMP-132: kli discovers and exposes Doctrine MCP tools

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Why

kli has no MCP client in its current profile, so Doctrine is available only through
one-off shell invocations. Doctrine already exposes its richer agent surface through
`doctrine serve --mcp`; mirror that catalogue into kli's native model tool set.

## Probe

On 2026-12-10 a direct stdio probe confirmed newline-delimited JSON-RPC 2.0,
MCP protocol `2024-11-05`, Doctrine server `0.48.3`, and 32 tools across review,
memory, onboarding, observation and dispatch. `tools/list` carries descriptions
and JSON input schemas.

## Proposed sketch

- Add a project-local Common Lisp extension that launches one persistent
  `doctrine serve --mcp --path <project>` subprocess.
- Perform `initialize`, `notifications/initialized`, and `tools/list` at install.
- Turn every discovered MCP tool into an ordinary kli tool, preserving its name,
  description and input schema; runners serialize `tools/call` over the shared
  process under a mutex.
- Translate MCP content and `isError` into native kli tool results.
- Keep process, streams, request counter, lock and generated contributions in the
  extension contribution's state. On failure, retract any partially installed tools
  and terminate the process; `/disable` and `/reload` retract all tools and terminate
  it cleanly.
- Treat startup/catalogue failure as extension installation failure rather than
  exposing a partial or stale tool set.

This is dynamic discovery, not a generated snapshot: a later Doctrine version's
catalogue takes effect on `/reload` without editing the extension.

## Implementation and verification

- `.kli/extensions/doctrine-mcp.lisp` uses kli's shipped persistent MCP client and
  native contribution lifecycle rather than duplicating JSON-RPC transport code.
- Installation discovers and installs every tool under the extension id. Partial
  installation retracts already-added tools and disconnects the child; normal
  `/reload` retraction finds the dynamic contributions by extension id and removes
  them before replacing the extension.
- The source reads as five Common Lisp forms; its helper definitions load in the
  running kli image and resolve the NixOS Doctrine installation.
- A real client handshake discovered all 32 tools, including `memory_search`.
- A real `tools/call` to `memory_search` with query `slynk` returned two records as
  one successful native kli tool result, then the child disconnected cleanly.
- `/reload` enabled `doctrine-mcp`; the model-called native `memory_search` tool
  returned the same two SLYNK memories. Dynamic discovery works end to end.

- IMP-133 subsequently generalised this implementation into
  `.kli/extensions/project-mcp.lisp`; Doctrine's endpoint, dynamic catalogue and
  `:doctrine-mcp` tool provenance are retained there.
