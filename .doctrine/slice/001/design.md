<!-- doctrine:section sec-1 -->
## Overview

orrery's Wayland bindings are generated at build time from protocol XML by a
vendored cl-wayland-client (DEC-001, ADR-001). Each protocol file becomes an
ASDF system, `com.andrewsoutar.cl-wayland-client.protocol/<subname>`, where
the *subname* is the file's path under a protocol directory without `.xml`
(e.g. `stable/river-xkb-bindings-v1`). Its Lisp package has the same name.

**Current behaviour.** `generated-system-dependencies`
(`vendor/cl-wayland-client/generator.lisp`) returns only the core `wayland`
system. That one list is both the system's ASDF `:depends-on` and its
package's `:use` list. A protocol that names another extension's interface
therefore:

- fails to load unless the other protocol happens to be loaded first (an
  unbound interface variable), and
- compiles calls to that protocol's enum marshallers as undefined functions,
  because they are looked up in its own package.

`river-xkb-bindings-v1` (needed for key bindings, IMP-002) is one such
protocol; layer-shell, libinput-config and xkb-config are others.

**Target behaviour.** The generator reads a protocol's XML, finds the
interface names it references but does not define, and finds which protocol
defines each. Those protocols join the dependency list (DEC-002). Load order
and symbol visibility both follow, because both already come from that list.
Interface pointers need nothing more: they resolve at load time through a
shared package once the defining protocol is loaded (research E1).

**Boundary.** The change is inside the generator's dependency computation and
its XML lookup. The code generator (`codegen.lisp`), the ASDF extension
(`asdf-generated-system`) and orrery's `src/` are untouched. A `justfile`
task to clear cached bindings and a unit test file are added.

How a system's dependencies are computed (new parts in bold):

```mermaid
flowchart LR
  A["ASDF asks for<br/>…protocol/stable/river-xkb-bindings-v1"] --> B[generated-system-dependencies]
  B --> C["find-protocol-xml<br/>(search roots)"]
  C --> D["**referenced-interfaces**<br/>(XML → names)"]
  B --> E["**interface-index**<br/>(all XML in roots:<br/>name → subname)"]
  D --> F["**protocol-dependencies**<br/>(names → subnames)"]
  E --> F
  F --> G["(…/wayland …/stable/river-window-management-v1)"]
  G --> H[ASDF :depends-on]
  G --> I[generated package :use]
```

The same list feeds both consumers (H, I); that is why one change fixes load
order and enum visibility together.

<!-- doctrine:section sec-2 -->
## Discovery mechanism

All new code lives in `vendor/cl-wayland-client/generator.lisp`, package
`com.andrewsoutar.cl-wayland-client.generator/generator`, marked `orrery:`.

### Search roots (shared by lookup and discovery)

Today `wayland-xml-name` searches `$WAYLAND_PROTOCOL_DIRS`, then XDG data
directories, with a `wayland/` vs `wayland-protocols/` split chosen by
subname. Discovery must see the same files in the same order, or the two could
disagree about which file defines a protocol. So one function owns the order:

```lisp
(defun protocol-search-roots ()
  "Directories holding protocol XML, in lookup order: each
$WAYLAND_PROTOCOL_DIRS entry, then each XDG data directory's
wayland-protocols/ and wayland/."
  (append (uiop:getenv-absolute-directories "WAYLAND_PROTOCOL_DIRS")
          (loop for dir in (cons (uiop:xdg-data-home) (uiop:xdg-data-dirs))
                collect (subpathname dir "wayland-protocols/")
                collect (subpathname dir "wayland/"))))

(defun find-protocol-xml (subname)
  (some (lambda (root) (probe-file (subpathname root subname :type "xml")))
        (protocol-search-roots)))
```

`wayland-xml-name` keeps its error message and calls `find-protocol-xml`;
`protocol-dirs-xml-pathname` is removed. Behaviour change: the core protocol
could now also be found under an XDG `wayland-protocols/`, and an extension
under XDG `wayland/`. No such files exist in practice; the order is otherwise
unchanged.

### Reading references (pure)

```lisp
(defun referenced-interfaces (document)
  "Names of interfaces DOCUMENT's arguments reference — interface= values and
the interface part of dotted enum= values — that DOCUMENT does not define.
Deduplicated, in document order."
  ...)
```

- Defined names: `name` of each `<interface>` element.
- Referenced names: for each `<arg>`, its `interface` attribute, and the
  interface part of its `enum` attribute via the existing `parse-dotted`
  (`utils.lisp:17`). `parse-dotted` is what codegen uses to name the
  marshaller, so discovery and codegen agree on what a reference is. An
  undotted enum resolves to its own interface and drops out as self-defined.

Example, `river-xkb-bindings-v1.xml` → `("river_seat_v1")`.

### Index of definitions

```lisp
(defun interface-index ()
  "Hash table, interface name → subname of the protocol that defines it, over
the protocol XML under PROTOCOL-SEARCH-ROOTS."
  ...)
```

- Subname = the file's path relative to its root, without `.xml`
  (`uiop:enough-pathname`). Core names (`wl_surface`, …) map to `"wayland"`.
- **Precedence.** Roots in `protocol-search-roots` order, matching
  `find-protocol-xml`. Within a root, files in ascending subname order. The
  first file to define a name wins.
- **Why within-root order matters.** wayland-protocols defines 13 interface
  names in two files of one root: `xdg_surface` and `xdg_popup` in
  `stable/xdg-shell/xdg-shell` and `unstable/xdg-shell/xdg-shell-unstable-v5`,
  and the `tablet` and `linux-dmabuf` interfaces in their `stable/` and
  `unstable/` versions. Directory listing order is unspecified, so without a
  sort the chosen definer could vary. Ascending subname order puts `stable/`
  before `staging/` before `unstable/`, so a shared name resolves to the
  stable protocol. The code comment states this and a test pins it.
- **Which files count.** Only documents whose root element is `<protocol>`;
  other XML in a root is skipped. A malformed file signals, naming the file:
  a broken file in a protocol directory is an environment fault to fix, not
  to hide.
- Built per call, no cache: ~56 ms for the 64 files in the dev shell
  (research).

### Dependencies (pure)

```lisp
(defun protocol-dependencies (subname document index)
  "Subnames of the protocols SUBNAME's DOCUMENT depends on: \"wayland\" plus
the definer of each referenced interface, deduplicated, without SUBNAME.
Signals an error naming any referenced interface INDEX does not know."
  ...)
```

The error matters: without it an unknown name surfaces later as an unbound
variable at load time, far from its cause.

### The method

```lisp
;;; orrery: depend on every protocol whose interfaces this one references.
(defmethod generated-system-dependencies append ((s protocol-system) subname)
  (unless (equal subname "wayland")
    (mapcar (lambda (dep) (concatenate 'string (component-name s) "/" dep))
            (protocol-dependencies subname
                                   (parse-protocol (first (wayland-xml-name subname)))
                                   (interface-index)))))
```

`parse-protocol` (pathname → DOM document) is factored out of
`generate-from-xml` so both parse the same way.

Invariants:

- A protocol never depends on itself; `wayland` depends on nothing.
- Every non-core protocol depends on `wayland` (as before).
- The method runs where the old one did: at system definition
  (`sysdef-generated-system-search`) and in `perform generate-op`.

Not handled, by choice: two protocols referencing each other produce an ASDF
circular-dependency error. No known protocol does this.

<!-- doctrine:section sec-3 -->
## Clearing cached bindings

Generated Lisp and its fasls live in the ASDF output cache, under the
translated `vendor/cl-wayland-client/generated/` directory. `generate-op`'s
only inputs are the XML files, so a change to the generator does not
regenerate cached bindings (research: touching `generator.lisp` left the
cached `generated.lisp` unchanged). After this patch a cached
`river-xkb-bindings-v1` would keep its old `:use` list.

A `justfile` task, run by hand after changing the generator:

```just
# Delete cached generated bindings. ASDF does not regenerate them when the
# generator changes, so run this after editing vendor/cl-wayland-client.
clean-bindings:
    {{sbcl}} --eval '(uiop:delete-directory-tree (asdf:apply-output-translations (asdf:system-relative-pathname "com.andrewsoutar.cl-wayland-client.protocol" "generated/")) :validate t :if-does-not-exist :ignore)'
```

Making generation depend on the generator's own source would remove the need,
but the user chose the manual task. The README's "Known limits" records the
limitation and names the task.

<!-- doctrine:section sec-4 -->
## Verification

New file `t/generator.lisp`, suite `generator` in `:unit`, loaded by
`orrery/tests`. `orrery/tests` gains a dependency on
`com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1`;
`orrery` itself does not (key bindings are IMP-002). The generator package is
reached through a local nickname, `gen`. Like the rest of the suite, the tests
need the dev shell's `WAYLAND_PROTOCOL_DIRS`, which also names the
wayland-protocols tree (read for `xdg_surface`), so discovery does not depend
on the XDG symlink farm.

Pure functions, on an inline XML fixture (parsed with `cxml:parse` from a
string):

| Test | Checks |
|---|---|
| `references-exclude-own-interfaces` | `interface=` naming an interface the file defines is not returned |
| `references-include-enum-interfaces` | `enum="c_v1.mode"` contributes `c_v1`; an undotted enum contributes nothing |
| `dependencies-map-through-index` | references map to their definers' subnames, plus `wayland`, deduplicated, without self |
| `unknown-reference-signals-error` | a reference absent from the index signals an error whose message names it |

Discovery against the dev shell's real XML, through
`generated-system-dependencies` on the primary system:

| Test | Checks |
|---|---|
| `xkb-bindings-depends-on-window-management` | deps = `…/wayland`, `…/stable/river-window-management-v1` |
| `river-cross-references-discovered` | layer-shell → window-management; libinput-config and xkb-config → input-management |
| `window-management-depends-only-on-wayland` | no extension dependencies |
| `shared-interface-name-resolves-to-stable` | `xdg_surface` (defined in stable and unstable xdg-shell) maps to `stable/xdg-shell/xdg-shell` |

Loaded bindings:

| Test | Checks |
|---|---|
| `xkb-bindings-use-window-management` | xkb package's use list contains the window-management package |
| `xkb-sees-seat-enum-marshaller` | `RIVER-SEAT-V1-MARSHAL-MODIFIERS`, found from the xkb package, is fbound and homed in window-management |

The last two fail today (research E1), which makes them the red tests.

Also:

- Before the red run and after the change: `just clean-bindings`, so the
  bindings are regenerated.
- A fresh load of `river-xkb-bindings-v1` shows no warnings from its
  generated file (by eye; `just lint` does not count vendored output).
- `just test`, `just lint` (0 warnings), `just integration` (the generator
  change touches every protocol's dependency list).

<!-- doctrine:section sec-5 -->
## Code impact

| Path | Change |
|---|---|
| `vendor/cl-wayland-client/generator.lisp` | add `protocol-search-roots`, `find-protocol-xml`, `parse-protocol`, `referenced-interfaces`, `interface-index`, `protocol-dependencies`; `wayland-xml-name` uses `find-protocol-xml`; remove `protocol-dirs-xml-pathname`; `generate-from-xml` uses `parse-protocol`; replace the `generated-system-dependencies` method. `orrery:` comments. |
| `vendor/README.md` | "Local changes": new entry for discovery and the shared search roots (folds in entry 1). "Known limits": remove the cross-protocol bullet; add that generator changes need `just clean-bindings`. |
| `justfile` | add `clean-bindings` |
| `orrery.asd` | `orrery/tests` depends on the xkb-bindings system; add `generator` component |
| `t/package.lisp` | local nickname `gen` for the generator package |
| `t/generator.lisp` | new, tests above |
| `flake.nix` | `WAYLAND_PROTOCOL_DIRS` gains `${wayland-protocols}/share/wayland-protocols`, so the dev shell provides the wayland-protocols tree directly (the flake previously shipped none). |

Unchanged: `codegen.lisp`, `vendor/asdf-generated-system/`, `src/`.

Governance: DEC-001 (vendored; patches marked and listed), ADR-001 (bindings
generated from the dev shell's XML, nothing generated checked in), DEC-002
(discovery). No open questions remain.

