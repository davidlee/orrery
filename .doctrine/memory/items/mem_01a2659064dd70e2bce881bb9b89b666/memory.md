`+id-alphabet+` is `23456789abcdefghijkmnpqrstuvwxyz` and ids are seven
characters of it (`nanoid`, `src/model/ids.lisp`), so a window or container id
reads `d7r6x55`, and its designator is `@d7r6x55`.

Contexts are the exception: their ids are small integers (`@3`).

Two consequences.

- A pattern that scrapes a tree line for `@[0-9]+` matches the context line and
  nothing else, and yields nothing at all for a window. Take `@` and what
  follows up to the next space, the *last* such match in the line: the id comes
  after the quoted title, which may itself hold an `@`, and a weight mark may
  follow the id.
- Digits mean two things. `parse-context-designator` reads a bare number as a
  1-based *position*; an id is always `@`-prefixed.
