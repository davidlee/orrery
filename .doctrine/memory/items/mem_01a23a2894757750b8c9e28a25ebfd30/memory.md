# cl-wayland-client: event handlers replace the generated default method

- `define-event` emits `(defgeneric <iface>-<event> ... (:method ((target <iface>) ...) nil))`.
- orrery's `defmethod` on the same class replaces that method (load-time
  "redefining" notices are expected; `just lint` ignores them).
- Subclassing proxies doesn't avoid this for objects river creates (new_id in
  events): the library instantiates the base class.
- Re-evaluating the generated `defgeneric` (e.g. regenerating bindings in a live
  image) can drop orrery's methods; reload `src/river.lisp` after it.
- See `vendor/README.md`, DEC-001.
