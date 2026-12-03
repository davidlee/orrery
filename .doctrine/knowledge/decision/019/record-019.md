# DEC-019: The extension seam is documented commands, variables and rules

The "Lisp machine" quality comes from named, documented, redefinable
commands and variables, not from extension machinery.

- An extension point is a command or variable with a name, documentation
  and describe-style introspection.
- A layout rule is a plain function (ADR-004 §2). Arrangement state is
  printable data (ADR-004).
- No hooks. ADR-003 already rules out hook machinery; gliver's
  hook-per-layout design is the cautionary case (`docs/GLIVER-VS-ARGEN.md`
  §8).
- No in-process bar, launcher or notifications: PRD-001 puts them out of
  scope. External bars (noctalia, waybar) are supported instead, through
  reserved space (REQ-019) and the query interface (REQ-020).
- Add an observer hook only where a real consumer needs one.

Shapes REQ-020.
