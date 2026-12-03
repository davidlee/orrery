;;;; Package definitions: one package per layer, plus the facade.
;;;;
;;;; A layer package :uses cl and every layer below it, and exports what the
;;;; layers above it, the facade or the tests name. Everything else stays
;;;; internal. See design § Layers and packages.

(defpackage #:orrery.foreign
  (:use #:cl #:cffi)
  (:export #:keysym-from-name #:keysym-name #:keysym-to-lower)
  (:documentation
   "L0: foreign libraries: libxkbcommon keysym lookups."))

(defpackage #:orrery.model
  (:use #:cl #:orrery.foreign)
  (:export
   ;; geometry
   #:rect #:rect-x #:rect-y #:rect-width #:rect-height
   #:has-area-p #:split-weighted #:align #:sendable-rect-p
   ;; rule form
   #:placement #:placement-p #:placement-rect #:placement-visible-p
   #:rule-traits #:make-rule-traits #:rule-traits-p #:rule-traits-axis
   #:rule-traits-transparent-p #:rule-traits-move-edge
   ;; lists
   #:neighbour #:swap-members #:same-members-p #:params-with
   ;; tree
   #:container #:container-p #:container-rule #:container-params
   #:container-children #:child #:child-p #:child-item #:child-weight
   #:tree-windows #:tree-container-of #:policy-position #:resolve-position
   #:tree-insert #:tree-remove-windows #:tree-swap #:tree-promote
   #:tree-set-rule #:tree-set-param #:tree-set-weight #:normalise
   ;; built-in rules
   #:share-h #:share-v #:master-stack #:overlay
   ;; resize
   #:*minimum-share* #:clamp-transfer #:trade-weight #:tree-move-edge
   #:master-stack-move-edge #:ignore-move-edge
   ;; evaluator and plan
   #:invalid-placements #:invalid-placements-rule #:active-child #:evaluate
   #:leaf-placement #:plan-placement #:arrange-operations #:render-operations
   ;; mailbox
   #:make-mailbox #:post #:take-all #:run-contained
   ;; gate
   #:make-gate #:through-gate #:close-gate #:gate-open-p
   ;; keys
   #:key #:make-key #:key-p #:key-keysym #:key-modifiers #:parse-key
   #:key-string #:invalid-key #:invalid-key-text #:invalid-key-token
   #:invalid-key-reason
   ;; keymaps
   #:keymap #:keymap-p #:empty-keymap #:keymap-bind #:keymap-unbind
   #:keymap-lookup #:keymap-keys #:target-kind
   ;; focus history
   #:history-raise #:history-remove
   ;; reconciliation
   #:binding-operations)
  (:documentation "L1: pure data and functions. No protocol, no threads but the
mailbox and gate locks."))

(defpackage #:orrery.wm
  (:use #:cl
        #:orrery.foreign
        #:orrery.model
        #:com.andrewsoutar.cl-wayland-client
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1)
  (:export
   ;; the WM and its state, for the layers above, the REPL and the tests
   #:wm #:*wm* #:wm-area #:wm-windows #:wm-finished-p #:wm-thread #:wm-display
   #:wm-display-name #:wm-manager #:wm-mailbox #:wm-gate #:wm-seats #:wm-outputs
   #:wm-xkb-bindings
   ;; the cell: one tree and its latest plan
   #:cell #:cell-p #:make-cell #:cell-tree #:cell-plan #:current-cell
   #:edit-tree #:cell-remove-windows #:*layouts*
   #:*new-window-position* #:adopt-window #:arrange
   ;; windows
   #:make-window #:window-proxy #:window-width #:window-height
   #:window-closed-p
   ;; seats and their focus
   #:make-seat #:seat-proxy #:seat-keymap #:seat-focus-history
   #:seat-removed-p #:seat-bindings #:seat-focus #:focus-window #:previous-window
   #:forget-window #:request-close #:*seat* #:current-seat #:*root-keymap*
   ;; binding presses
   #:press-binding
   ;; outputs
   #:make-output #:output-proxy #:output-x #:output-y #:output-width
   #:output-height
   ;; the manage and render steps
   #:manage #:render
   ;; ending the session, from a manage sequence
   #:end-session)
  (:documentation "L2: WM state, seats, and the manage and render steps."))

(defpackage #:orrery.river
  (:use #:cl
        #:orrery.foreign
        #:orrery.model
        #:orrery.wm
        #:com.andrewsoutar.cl-wayland-client
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1)
  (:import-from #:com.andrewsoutar.cl-wayland-client/core
                #:wayland-proxy #:dispatch-wayland-event)
  (:export)
  (:documentation "L3: thin adapters from river protocol events to WM state."))

(defpackage #:orrery.session
  (:use #:cl
        #:orrery.foreign
        #:orrery.model
        #:orrery.wm
        #:orrery.river
        #:com.andrewsoutar.cl-wayland-client
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1)
  (:export
   #:start #:stop #:refresh #:call-in-wm #:spawn #:not-running #:no-answer
   #:update-keymap #:bind #:unbind #:defkeymap)
  (:documentation "L4: the WM thread and the runtime API other threads use."))

(defpackage #:orrery.commands
  (:use #:cl
        #:orrery.foreign
        #:orrery.model
        #:orrery.wm
        #:orrery.river
        #:orrery.session)
  (:export
   #:spawn-terminal #:close-window
   ;; focus
   #:focus-last #:focus-next #:focus-previous
   ;; tree edits
   #:swap-next #:swap-previous #:promote #:cycle-layout #:set-layout
   ;; resizing
   #:*resize-step* #:move-edge #:grow-left #:grow-right #:grow-up #:grow-down
   #:shrink-left #:shrink-right #:shrink-up #:shrink-down)
  (:documentation "L5: commands and the default keymap."))

(defpackage #:orrery
  (:use #:cl
        #:orrery.foreign
        #:orrery.model
        #:orrery.wm
        #:orrery.river
        #:orrery.session
        #:orrery.commands)
  (:export
   ;; session
   #:start #:stop #:refresh #:call-in-wm #:spawn #:*wm*
   ;; keymaps
   #:bind #:unbind #:defkeymap #:*root-keymap* #:parse-key #:invalid-key
   ;; rules
   #:share-h #:share-v #:master-stack #:overlay #:placement
   #:rect #:rect-x #:rect-y #:rect-width #:rect-height #:split-weighted
   #:rule-traits #:make-rule-traits
   ;; the cell
   #:current-cell #:cell-tree #:cell-plan #:edit-tree #:*layouts*
   #:*new-window-position*
   ;; tree edits, for EDIT-TREE at the REPL
   #:container #:child #:tree-windows #:tree-set-rule #:tree-set-param
   ;; read-only WM state, for the REPL and tests
   #:wm-windows #:wm-area #:window-width #:window-height
   ;; default commands
   #:spawn-terminal #:close-window #:focus-last #:focus-next #:focus-previous
   #:swap-next #:swap-previous #:promote #:cycle-layout #:set-layout
   #:*resize-step* #:move-edge #:grow-left #:grow-right #:grow-up #:grow-down
   #:shrink-left #:shrink-right #:shrink-up #:shrink-down)
  (:documentation
   "The REPL API: the facade over the layer packages, with no code of its own.

The tree, its rects and the plan are values. The readers (cell-tree,
cell-plan, container-children, container-params) return stored structure
shared with the cell: read it, never modify it; change the tree only through
edit-tree.

Pick up code changes by reloading orrery, never a protocol system: reloading
the protocol would regenerate bindings the running WM holds proxies for.
Reloading orrery resets the root keymap to its defaults and drops any
bindings made from the REPL.

Start a fresh Lisp image once, after this split lands: an image that loaded
the old single orrery package holds symbols such as orrery::start that
conflict with the layer packages' symbols of the same names when the new
facade is defined."))
