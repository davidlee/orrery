# IMP-130: The command surface as UX: a design exercise over every shipped command

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-10 by the user in the RFC-003 review: *"LLMs don't tend to design
nice APIs unless explicitly instructed to, and that's part of the exercise here;
the API is UX. The whole command surface area probably needs a design exercise."*

Most of what a user does in orrery is a bound command, and config is where
policy lives (`PRD-003`). So the command surface is both the product's UX and
its teaching material: whatever shape it offers is what the next human and the
next LLM-written config imitate. It has grown case by case — movement, focus,
zoom, rules, layout operations, and now pins and pads — with naming, parameter
order and primitive-versus-affordance left unexamined.

## The exercise

1. **Inventory** every exported command and primitive by kind — query
   (predicate), setter, composite (toggle, cycle, transfer), and policy shipped
   in config — recording the shape of each: name, arity, parameter order,
   what it returns.
2. **Against `DEC-243`** (a toggle is sugar over a query and a setter): which
   existing toggles have no setter behind them, and which composites need a read
   they should not need.
3. **Conventions, written once**: verb-noun for commands, `-p` for predicates,
   `with-` / `set-` for mutators, where window / context / flag sit in the
   argument list, and when a command takes the focused item implicitly versus an
   explicit argument.
4. **The boundary**: which names ship as commands, which as primitives for
   config (`PRD-003`), which are key bindings only. `IMP-129` is the overlay
   case of this question.
5. **The read half**: the same predicates serve the REPL, `:through` mode and
   the control socket (`IMP-081`, `IMP-083`); `DEC-223`'s registration shape
   says where a command's documentation lives.

## Output

A short standard of conventions plus a list of concretions — not a big-bang
refactor. No code changes until the inventory exists.
