## Models

overall preference & availability:

- Claude subscription: primary provider; weekly / 5h rate limits reliably exhausted
  - Fable: big picture / very high complexity - architecture, product design, etc.
  - Opus: general duty for judgement tasks
    e.g. design, planning, complex execution
  - Sonnet: lower judgement worker with strong adherence
    e.g. mechanical implementation, planning commitment ledgers
  - Haiku: not sure,
    - I tend to use deepseek for anything I might use Haiku for but maybe I need to run some evals
    - Cheap under 100k, expensive above it

- Codex subscription: secondary provider for architecture & review; limited usage
  - 6.2 Sol: really good reviewer. Stronger model than Opus on some dimensions (e.g. maths / formal logic)
  - 6.2 Astra: Fable alternative
  - 6.2 Terra: Sol substitute for less complex work
  - Luna: not used much.

- Deepseek Flash: anthropic substitution to extend subscription; faster research & implementation agents
  - via quotient: custom read/write bwrap forms, limits and parallel execution; good MCP ergonomics
    - leash skill:
      - slave quotient workers to a frontier model. Benefits include preserving the supervisor's context & extending its session lifetime
    - for research: deespeek is really fast; it's a little loose on line numbers and facts sometimes but smart + fast enough to more than make up for it
    - for implementation: deepseek is a capable implementation agent; benefits from an adherent model's oversight, but can drive a slice in a pinch.
  - Deepseek is not multi-modal, which is problematic for some UI dev tasks (must write code to verify layout e.g. as ascii art)
