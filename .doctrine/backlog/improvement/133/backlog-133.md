# IMP-133: kli discovers and exposes Quotient MCP tools

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Why

Quotient provides delegated Pi workers through a stdio MCP server. Exposing its
catalogue as native kli tools lets the harness delegate bounded recon, mechanical
implementation and other context-saving work directly.

## Probe

On 2026-12-10, `quotient help` reported its command surface. Running `quotient`
with no arguments completed an MCP handshake as Quotient `0.7.0`, negotiating
protocol `2025-06-18`. Dynamic discovery returned five tools: `pi_agent`,
`pi_agent_start`, `pi_agent_wait`, `pi_agent_ack`, and `pi_agent_cancel`.

## Proposed sketch

- Generalise the existing Doctrine bridge's small lifecycle into a shared
  project-MCP extension rather than duplicate its transport/install/retract code.
- Keep one persistent child per configured server: Doctrine with its existing
  arguments and Quotient with no arguments.
- Discover and install each catalogue under its own extension provenance; preserve
  kli's native MCP parameter/result mapping and cleanly disconnect both on reload.
- Keep the model tool names exactly as published; the two catalogues do not collide.
- Verify reload preserves the 32 Doctrine tools and adds all five Quotient tools,
  then make a harmless bounded `pi_agent` call.

## Implementation and verification

- Replaced the single-server `doctrine-mcp.lisp` with
  `.kli/extensions/project-mcp.lisp`: one compact lifecycle and one explicit
  server table, with no duplicated transport or teardown logic.
- Each discovered tool retains `:doctrine-mcp` or `:quotient-mcp` provenance.
  The parent lifecycle explicitly retracts those child contributions before
  disconnecting both clients, including partial-install rollback.
- Quotient calls use a finite 300-second transport bound instead of kli's generic
  30-second isolated-process default; this accommodates `pi_agent` and bounded
  `pi_agent_wait` calls without changing the global default.
- The source reads as eleven Common Lisp forms and its helper definitions load in
  the running kli image. Direct discovery confirmed the five-tool catalogue.
- A real bounded `pi_agent` call completed one request with no tool calls and
  returned `READY`. The deliberately low 2,000-token context ceiling classified
  the run as `ceiling_exceeded` because the profile itself occupied 2,661 tokens;
  this confirms refusal/result mapping as well as transport operation.
- `/reload` enabled `project-mcp` and removed the former `doctrine-mcp` unit. A
  native `memory_search` still returned the expected two SLYNK records.
- A native `pi_agent` call completed one request with no tool calls, final result
  `QUOTIENT-READY`, and ordinary `completed`/`stop` status. Both catalogues work
  end to end through the shared lifecycle.
