;;;; Package definitions: one package per layer, plus the facade.
;;;;
;;;; A layer package :uses cl and every layer below it, and exports what the
;;;; layers above it and the facade name. Names only the tests use sit at the
;;;; end of an export list, under "test hooks". Everything else stays
;;;; internal. See design § Layers and packages.

(defpackage #:orrery.foreign
  (:use #:cl #:cffi)
  (:export
   ;; libxkbcommon
   #:keysym-from-name #:keysym-name #:keysym-to-lower
   ;; cairo: an ARGB32 image surface over caller-owned memory, a context,
   ;; fills, paths, clips and toy text
   #:+cairo-format-argb32+ #:+cairo-status-success+
   #:+cairo-font-slant-normal+ #:+cairo-font-weight-normal+
   #:+cairo-fill-rule-even-odd+
   #:cairo-format-stride-for-width #:cairo-image-surface-create-for-data
   #:cairo-surface-status #:cairo-surface-flush #:cairo-surface-destroy
   #:cairo-create #:cairo-status #:cairo-destroy #:cairo-save #:cairo-restore
   #:cairo-set-source-rgba #:cairo-rectangle #:cairo-fill #:cairo-clip
   #:cairo-set-fill-rule #:cairo-line-to #:cairo-close-path
   #:cairo-translate #:cairo-rotate
   #:cairo-select-font-face #:cairo-set-font-size
   #:cairo-font-ascent-descent #:cairo-ink-left-width
   #:cairo-move-to #:cairo-show-text #:cairo-status-to-string
   ;; shared memory
   #:+mfd-cloexec+ #:+prot-read+ #:+prot-write+ #:+map-shared+
   #:memfd-create #:%ftruncate #:mmap #:munmap #:%close #:map-failed-p
   ;; statx
   #:file-status)
  (:documentation
   "L0: foreign libraries: libxkbcommon keysym lookups, cairo drawing into
caller-owned memory, shared memory, and statx."))

(defpackage #:orrery.model
  (:use #:cl #:orrery.foreign)
  (:export
   ;; geometry
   #:rect #:rect-x #:rect-y #:rect-width #:rect-height #:split-weighted
   #:inset-rect #:rect-holds-point-p #:rect-union #:rect-intersection #:scale-rect #:rect-moved
   #:rect-fraction
   #:rect-extent #:rect-slice
   #:clamp-offset
   ;; displays
   #:display-identity #:display-identity-connector #:display-identity-description
   #:same-identity-p #:matched-monitors #:focused-among #:shown-context
   #:monitors-by-position #:monitor-towards #:crossing
   ;; style
   #:ring #:make-ring #:ring-width #:ring-focused #:ring-unfocused
   #:ring-reserved-p
   #:style #:+style-slots+ #:make-style #:style-inner-gap #:style-padding #:style-rings
   #:style-bar-height #:style-title-bars #:style-dialog-title-bars
   #:style-tab-focused
   #:style-tab-active #:style-tab-inactive #:style-bar-focused
   #:style-bar-active #:style-bar-inactive #:style-bar-minimised
   #:style-bar-border
   #:style-font-family #:style-font-size
   #:style-selection-width #:style-selection-colour #:style-pad-dim
   #:style-split-width #:style-split-colour
   #:style-float-offset #:style-float-margin #:style-float-shadow
   #:colour #:premultiplied-rgba #:gap-shares #:reserved-width #:rings-width #:style-with
   #:style-inner-border #:style-outer-border #:style-container-border
   #:style-embed-border
   #:style-nested-gap #:style-strip-centre #:style-strip-centre-fitting
   #:style-title-badge #:style-layout-icons #:style-icon-size #:style-pinned #:style-classified #:pinned-style
   #:icon-p #:icon-steps #:*layout-icons*
   #:gaps-shown-p #:+context-style-keys+ #:toggled-gaps #:toggled-title-bars
   ;; rule form
   #:placement #:placement-rect #:placement-visible-p #:placement-request
   #:placement-lines #:placement-suppressed-p
   #:placement-with #:hidden-placement #:title-request #:folded-request
   #:folded-along
   #:rule-traits #:make-rule-traits #:rule-traits-with #:rule-traits-axis
   #:rule-traits-transparent-p #:rule-traits-move-edge #:rule-traits-step
   #:rule-traits-beside #:rule-traits-entry #:rule-traits-cross-rule
   #:rule-traits-mirror
   #:rule-traits-reserve #:rule-traits-root-only-p #:rule-traits-style-params
   #:rule-traits-child-insets #:rule-traits-collapses #:rule-collapses-p
   #:rule-traits-weightless-p #:rule-weightless-p
   #:rule-axis #:rule-mirror #:rule-handler #:rule-reserve #:rule-root-only-p
   #:rule-style-params #:rule-child-insets
   ;; sides
   #:axis-step #:side-rule #:side-ordered
   ;; direction handlers, by name
   #:default-move-edge #:default-step #:default-beside #:default-entry
   #:run-move-edge
   ;; lists
   #:neighbour #:cycle-after #:mru-raise #:tidy-sequence
   ;; ids
   #:nanoid #:+id-alphabet+ #:make-minter
   ;; tree
   #:container #:container-id #:container-rule #:container-params
   #:container-children
   #:child #:child-item #:child-weight #:child-width #:child-marks #:child-box #:tree-child
   #:zoom #:zoom-mark #:mark-key #:marks #:with-mark #:tree-set-marks
   #:toggled-marks #:marked-minimised-p #:minimised-p #:open-windows #:suppressed-windows #:unsuppressing #:item-to-open #:opening-lineage #:folded-away-p
   #:embed #:embed-p #:embed-context-id #:embed-monitor-id #:tree-embeds #:item-embeds
   #:same-leaf-p
   ;; a cell whose display is away
   #:guest #:guest-leaf #:guest-owed-to
   #:displacement #:displacement-tree #:displacement-floating
   #:contents #:contents-tree #:contents-floating #:contents-guests #:contents-leaves
   #:displace #:take-back #:owed-only-to #:settled-guests #:settled-root
   #:displacement-without-ids
   #:shown-tree #:shown-embeds
   #:embedded-p #:embedded-context-id #:embedded-monitor-id
   #:tree-windows #:inside-p #:tree-container-of
   #:find-container #:forest-container #:same-item-p #:item-in-tree #:resolved-item #:stamp-ids
   #:without-ids
   #:policy-position #:entry-site #:lifted-entry #:new-window-policy #:recent-tile
   #:hint #:hint-target #:hint-side
   #:tree-insert #:tree-remove-windows #:tree-swap #:tree-swap-items
   #:tree-unwrap #:tree-unwrap-spread #:tree-insert-run
   #:tree-to-end #:tree-sibling
   #:floated #:unfloated #:floating-windows #:floating-entry
   #:holding-entry #:holding-tree #:+no-least+ #:floating-style #:settled-entry #:stamp-child
   #:floating-window-box #:with-entry #:entry-of #:taken-out #:with-holding-tree #:replaced #:exchanged
   #:window-layer #:layer-windows
   #:occurrence-child #:occurrence-marks #:with-occurrence-marks #:without-windows
   #:container-rotated #:container-mirrored #:rule-mirrored #:container-equalised
   #:tree-group #:tree-joined
   #:tree-set-rule #:tree-set-param #:tree-clear-param #:container-with-rule
   #:edit-container
   #:tree-cycle-column-width #:tree-cycle-share
   #:rule-params-key #:rule-params #:stored-rule-params
   #:*rule-defaults* #:rule-defaults #:rule-default
   #:container-with-param
   #:tree-equal-p
   ;; seat selection
   #:selected-lineage #:selection-level #:selection-extent
   #:raise-selection #:lower-selection #:shrunk-selection
   #:edit-through-selection #:selection-in-tree #:outlined-container
   #:unwrap-selection #:selected-item #:selected-items #:selected-windows
   #:item-windows #:selected-unit #:run-unit
   #:edit-run #:extended-selection #:selection-far-end
   #:selection-of #:group-selection #:arrived-selection #:sibling-step
   ;; built-in rules
   #:share-h #:share-v #:master-stack #:grid #:overlay #:tabbed #:tab-reserve
   #:accordion #:accordion-params #:accordion-move-edge #:params-over
   #:bar-extent #:bar-params
   #:master-columns #:master-stack-columns #:with-master #:left-count
   #:left-max-adjusted #:run-h #:run-width #:run-margin #:run-extent
   #:run-duration #:run-easing #:invalid-motion-params #:run-params
   ;; resize
   #:clamp-transfer #:trade-weight #:weight-sharers #:tree-move-edge
   #:resize-selection
   ;; direction
   #:entry-predecessor #:column-top #:tree-move #:tree-join #:travel-selection
   #:step-origin #:plan-neighbour
   #:group-partner
   #:focus-stop #:focus-stop-p #:focus-stop-subject #:focus-stop-window
   #:focus-stop-rect #:focus-stop-strip #:step-towards #:bar-item-rects #:subject-window
   #:reach-pool #:reach-step
   #:master-stack-mirror
   ;; zoom decisions
   #:requested-zoom #:marked-p #:occurrence-zoom #:held-zoom
   ;; evaluator and plan
   #:evaluate #:evaluate-shown #:plan-placement #:placement-tile-box #:arrange-operations #:render-operations
   #:border-box #:plan-layer #:plan-box #:plan-holding-tree
   ;; the plan
   #:plan #:make-plan #:plan-windows #:plan-containers #:plan-style
   #:plan-tree #:plan-floating #:plan-area #:plan-history #:plan-stacking #:plan-dialogs
   #:plan-camera
   #:plan-classifications #:plan-subject-styles #:subject-style
   #:plan-bars #:bar-kind #:bar-subject #:bar-bounds #:bar-reserve #:bar-active-p
   #:bar-orientation #:bar-minimised-p #:bar-caption-window
   #:bar-request-kind #:bar-request-height #:bar-request-orientation
   #:plan-inputs #:make-plan-inputs #:plan-inputs-with
   #:plan-inputs-tree #:plan-inputs-floating #:plan-inputs-area #:plan-inputs-history
   #:plan-inputs-style #:plan-inputs-camera #:plan-inputs-stacking #:plan-inputs-dialogs
   #:plan-inputs-follow
   #:plan-inputs-classifications
   #:make-zoom-inputs
   #:plan-current-p #:origin-camera #:camera-rect #:camera-following #:camera-centring
   #:camera-within #:camera-x
   #:camera-then #:offset-camera #:frame-plan
   ;; the motion layer
   #:make-motion #:motion-offset #:easing-strip-p #:next-tick
   #:easing-remaining #:drawn-fold-edges #:drawn-fold-motions #:fold-after
   #:fold-placements #:call-with-folds #:*frame-placements*
   #:strip-after #:drawn-strip-plan #:drawn-strip-motion #:drawn-strip-offset
   #:plan-tiles #:padded-area #:item-entries #:leaf-insets #:leaf-outset
   #:lifted-box #:lifted-run-box #:floated-box #:lift-placement #:floating-tile #:moved-box
   #:opened-float-box #:client-size-box #:centred-float-box
   #:resized-tile #:resized-box #:stretched-box #:nudged-box #:side-extent
   #:side-offset #:float-room #:float-min-tile #:+float-min-side+
   #:show-floating #:floating-order #:stacked-above #:show-camera #:unsendable-float #:unsendable-float-window
   #:hit-tile #:plan-hit-rects #:plan-zooms #:plan-zoom-of
   #:plan-fullscreen-p #:plan-places-visible-window-p
   #:show-zoom #:shown-plan #:told-zoom #:zoom-operations
   #:active-occurrence
   ;; the display: tiers composed from the cells' plans
   #:tier #:make-tier #:tier-with-plan #:tier-cell #:tier-monitor #:tier-layer
   #:tier-plan #:tier-windows #:tier-suppressed
   #:items-without #:plan-without #:owned-only #:owned-plan #:layer-plan
   #:compose-display
   #:covering-windows #:tiers-above #:monitor-tiers #:drawn-tiers
   #:zoomed-float-drawn-p #:tiers-in-sight
   #:tier-focus #:display-render-operations
   #:owned-tiers #:focusable-tiers #:recent-owned-window #:next-tier-window #:cell-window
   #:container-entry #:container-entry-container #:container-entry-rect
   #:container-entry-content #:container-entry-outline
   #:container-entry-visible-p
   #:container-entry-active #:hidden-entry
   ;; presses on bars
   #:*drag-threshold*
   #:press #:make-press #:press-subject #:press-cell #:press-shaded-p
   #:clicks #:make-clicks #:clicks-press #:clicks-pressed #:clicks-released
   #:clicks-dragged #:passes-threshold-p
   ;; the drag
   #:drag #:drag-p #:make-drag #:tile-drag-p #:drag-kind #:drag-cell #:drag-window #:drag-start
   #:drag-plan #:drag-edges #:drag-grips #:drag-point #:drag-past-threshold-p
   #:drag-item #:drag-floating-p #:drag-proposal #:drag-hint
   #:drag-flipped #:drag-as-held #:drag-proposed #:placing-p #:carries-whole-float-p #:carry-layer #:drag-watched-modifiers
   #:drag-edge #:make-drag-edge #:drag-edge-p #:drag-edge-edge #:drag-edge-owner #:drag-edge-extent
   #:make-grip #:grip-cell #:grip-item #:grip-last
   #:drag-live-p #:drag-updated #:drag-moved #:drag-wrote #:resize-edges #:resized-trees
   #:grow-edges #:float-edges #:drag-box-sides
   #:grid-edges #:nearest-edge
   ;; the drop proposal and its pure applier
   #:proposal #:proposal-operation #:proposal-target #:proposal-where
   #:proposal-box #:proposal-window #:proposal-windows #:proposal-onto
   #:carried-item #:bar-carried-item #:dropped #:attached #:detached
   #:drop-proposal #:drop-site #:press-site #:layer-shows-p #:*drop-band-width* #:hint-box
   ;; desired chrome
   #:chrome-item #:chrome-item-key #:chrome-item-origin #:chrome-item-width
   #:chrome-item-height #:chrome-item-orientation #:chrome-item-picture
   #:chrome-item-press-regions #:chrome-item-shown #:chrome-item-shown-box
   #:cut-chrome
   #:chrome-key-kind #:chrome-key-window #:shadow-key #:shadow-strip-rects
   #:shadow-strips #:pad-dim-key #:pad-dim-item #:message-item
   #:chrome-parts #:joined-chrome
   #:press-region #:make-press-region #:press-region-box
   #:press-region-window #:press-region-subject #:press-region-cell #:press-region-title-p
   #:press-boxes #:pressed-region
   #:chrome-operations #:rect-outline #:raise-operations
   #:stack-operations #:outline-operations
   #:drop-outlines #:drop-key
   #:*drop-hint-colours* #:*drop-grabbed-colour* #:*drop-outline-width*
   ;; containment: the one handler, its sink and what reports render
   #:call-contained #:failure-kind #:*report-contained* #:report-contained #:condition-report #:*report-length-limit* #:on-one-line #:bounded-line #:frame-names
   #:say-guarded #:default-report
   ;; mailbox
   #:make-mailbox #:post #:take-all #:drain #:run-contained
   ;; the handoff, from the WM thread to the saver, the change queue and the wakes
   #:seconds-after #:deadline-after #:seconds-until
   #:make-handoff #:handoff-put #:handoff-take #:handoff-wait
   #:handoff-wait-closed #:handoff-close
   #:make-wakes #:wakes-instants #:wakes-ticking-p #:wakes-closed-p
   #:set-wake #:set-ticking #:close-wakes #:await-wake
   ;; the attempt to lock the session
   #:lock-attempt-after #:lock-attempt-locker #:lock-attempt-deadline
   ;; the stop's one re-request
   #:re-request-stop-p
   #:make-change-queue #:change-queue-put #:change-queue-take
   #:change-queue-close
   ;; gate
   #:make-gate #:through-gate #:close-gate #:gate-open-p
   ;; keys, buttons and wheels
   #:key #:key-keysym #:key-modifiers
   #:button #:button-code #:button-modifiers
   #:scroll-axis #:scroll-axis-p #:scroll-axis-orientation #:scroll-axis-modifiers
   #:scroll-axis-wheel #:designator-trigger
   #:parse-key #:key-string #:designator-with-modifiers #:invalid-key #:modifier-bits
   ;; scroll accumulation
   #:make-scroll #:scroll-by #:scroll-stopped
   ;; keymaps
   #:keymap #:empty-keymap #:keymap-bind #:keymap-unbind
   #:keymap-lookup #:keymap-heading #:keymap-keys #:keymap-targets #:keymap-rows
   #:keymap-while-locked
   #:keymap-triggers #:unnamed-wheels #:target-kind #:keymap-target-p
   #:target-call #:accepts-argument-count-p
   #:keymap-exit #:keymap-held #:keymap-cancel-p #:keymap-eats-p #:keymap-through-p
   #:parse-exit-rule #:injected-cancel-keys #:keymap-with-cancel-keys
   #:keymap-with-fallthrough
   #:keymap-fact
   #:invalid-exit-rule #:invalid-exit-rule-designator
   ;; focus history
   #:occurrence #:occurrence-cell #:occurrence-window
   #:history-in #:history-windows #:history-positions #:history-append #:history-drop
   #:recent-first
   ;; mode decisions
   #:leaves-on-command-p #:leaves-on-unbound-p #:released-p
   #:entered-keymap #:watched-modifiers #:eat-request
   ;; the pending gestures
   #:pending-step #:pending-step-p #:pending-step-subject #:pending-step-cell #:step-onto
   #:pending-switch #:pending-switch-p #:start-switch #:switch-step
   #:switch-candidate #:switch-forget #:switch-drop #:effective-history
   ;; reconciliation
   #:binding-operations
   ;; test hooks: used only by the tests
   #:await-waitable
   #:has-area-p #:align #:sendable-rect-p
   #:placement-p #:rule-traits-p #:ring-p #:style-p
   #:plan-p #:make-container-entry #:container-entry-p #:round-rect
   #:only-in #:swap-members #:same-members-p #:same-set-p #:params-with
   #:container-p #:child-p #:tree-set-weight #:normalise
   #:marks-p #:child-with #:reitem #:fresh-child #:opened-child
   #:lineage #:replant #:place-child #:move-child
   #:group-children
   #:*minimum-share* #:master-stack-move-edge
   #:master-stack-step #:master-stack-beside #:master-stack-entry #:side-span
   #:invalid-placements #:invalid-placements-rule #:active-child #:recent-window
   #:leaf-placement #:make-chrome-item #:chrome-item-p
   #:placed-bars #:plan-item-rects #:bar-tab-steps #:placed-bar-bar #:placed-bar-box
   #:make-key #:key-p #:make-button #:button-p
   #:make-wheel #:make-scroll-axis
   #:invalid-key-text #:invalid-key-token
   #:invalid-key-reason #:keymap-p
   ;; control
   #:refusal #:refuse
   #:parameter #:make-parameter #:parameter-p #:parameter-name
   #:parameter-type #:parameter-optional-p
   #:type-name #:type-parse #:type-resolve #:make-parameter-type
   #:entry #:make-entry #:entry-p #:entry-name #:entry-kind #:entry-parameters
   #:entry-documentation #:entry-function #:entry-fields #:entry-line
   #:table #:make-table #:table-p #:table-entries #:table-types
   #:wire-name #:table-add-entry #:table-add-type #:find-entry #:find-type
   #:table-entry-list #:text-before
   #:*serving-table*
   #:find-by-wire-name
   #:parse-context-designator #:parse-window-designator #:parse-string-argument
   #:*tier-names* #:parse-tier-name #:*pad-modes* #:parse-pad-mode
   #:*minimise-scopes* #:parse-minimise-scope
   #:*output-directions* #:parse-output-designator
   #:request #:make-request #:request-p #:request-command #:request-arguments
   #:request-lines-p #:request-actor #:*actors* #:winning-actor
   #:subscription #:make-subscription #:subscription-p #:subscription-events
   #:request-error #:make-request-error #:request-error-p #:request-error-name
   #:request-error-message
   #:call #:make-call #:call-p #:call-entry #:call-arguments #:call-lines-p
   #:parse-request #:validate-request #:perform-call
   #:outcome-reply #:error-reply #:request-error-reply #:encode-reply #:json-object
   #:snake-case #:encode-item #:item-line #:clean-line-text
   ;; processes: a stat text and descent
   #:stat-fields #:stat-parent-pid #:process-ancestry #:descends-from-p
   ;; attributes
   #:attribute-payload #:attribute-payload-map #:merge-attributes
   #:checked-merge-attributes #:copy-attribute-record #:attribute-payload-p
   #:attribute-value-p #:attribute-record-p #:within-record-bounds-p
   #:parse-attributes #:attribute-key-p #:attribute-string-p
   #:*attribute-operators* #:parse-attribute-designator #:attribute-matches-p
   #:+max-attribute-key-length+ #:+max-attribute-value-length+
   #:+max-attribute-array-length+ #:+max-attribute-keys+ #:+max-attribute-bytes+
   ;; restart state
   #:+restart-state-format+ #:restart-format-readable-p #:+restart-state-max-bytes+
   #:+restart-state-max-depth+ #:restart-state-fits-p
   ;; the box check a window claim makes of a box from user config
   #:box-problem
   #:context-facts #:make-context-facts #:context-facts-p
   #:context-facts-id #:context-facts-role #:context-facts-ordinal
   #:context-facts-name #:context-facts-policy #:context-facts-visited-p
   #:context-facts-floats-shown-p #:context-facts-style-changes
   #:context-facts-attributes #:context-facts-cells
   #:context-facts-last-monitor
   #:window-facts #:make-window-facts #:window-facts-p
   #:window-facts-identifier #:window-facts-id #:window-facts-box
   #:window-facts-width #:window-facts-height
   #:window-facts-attributes #:window-facts-fullscreen-requested-p
   #:window-facts-maximize-requested-p
   #:snapshot #:make-snapshot #:snapshot-p
   #:snapshot-contexts #:snapshot-windows #:snapshot-focus #:snapshot-monitors
   #:snapshot-keyboard #:snapshot-keymap #:snapshot-run #:snapshot-lingers #:snapshot-idleness
   #:snapshot-actor
   #:snapshot-with #:keyboard-fact
   #:live-context #:make-live-context #:live-context-p
   #:live-context-id #:live-context-role #:live-context-ordinal
   #:live-context-name
   #:live-context-policy #:live-context-visited-p #:live-context-floats-shown-p
   #:live-context-style-changes #:live-context-attributes
   #:live-context-cells
   #:cell-facts #:make-cell-facts #:cell-facts-p #:cell-facts-monitor #:cell-facts-tree
   #:cell-facts-floating #:cell-facts-guests #:cell-facts-displacement
   #:monitor-facts #:make-monitor-facts #:monitor-facts-p #:monitor-facts-id
   #:monitor-facts-description #:monitor-facts-connector #:monitor-facts-held
   #:monitor-facts-host #:monitor-facts-pad
   #:live-monitor #:make-live-monitor #:live-monitor-p #:live-monitor-rect
   #:live-monitor-connected-p
   #:live-window-facts #:make-live-window-facts #:live-window-facts-p
   #:live-window-facts-title #:live-window-facts-app-id
   #:live-window-facts-pending-hold-p #:live-window-facts-classifications
   #:live-window-facts-classification-sources #:live-window-facts-output #:saved-windows
   #:saved-state #:make-saved-state #:saved-state-p
   #:saved-state-contexts #:saved-state-windows #:saved-state-focus
   #:saved-state-monitors
   #:saved-context #:make-saved-context #:saved-context-p
   #:saved-context-id #:saved-context-role #:saved-context-ordinal
   #:saved-context-name
   #:saved-context-policy #:saved-context-visited-p #:saved-context-floats-shown-p
   #:saved-context-style-changes #:saved-context-attributes
   #:saved-context-cells
   #:restart-datum-p #:param-entry-p
   #:encode-restart-state #:read-restart-header #:decode-restart-state
   #:saved-state-ids #:restored-minter #:restart-state-fault
   #:partitioned-contexts #:restored-pad
   #:+monitors-format+ #:+upgraded-monitor-id+ #:monitors-body #:decode-monitors-body
   #:upgraded-body #:saved-embed-monitor #:settled-references
   #:tree-from-saved #:floating-from-saved #:guests-from-saved #:snapshot-equal
   #:same-saved-state-p
   ;; events
   #:*event-table* #:change-events #:outputs-fact #:event-line #:time-text #:+unix-epoch+
   #:next-linger #:linger-lasted #:stamp-lingers #:change-actor
   #:context-label #:context-change-message
   #:unknown-event #:wanted-event-p)
  (:documentation "L1: pure data and functions. No protocol, no threads but the
mailbox and gate locks."))

(defpackage #:orrery.wm
  (:use #:cl
        #:orrery.foreign
        #:orrery.model
        #:com.andrewsoutar.cl-wayland-client
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-layer-shell-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-axis-bindings-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-workspace-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-activation-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/viewporter/viewporter
        #:com.andrewsoutar.cl-wayland-client.protocol/staging/single-pixel-buffer/single-pixel-buffer-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/staging/ext-idle-notify/ext-idle-notify-v1)
  (:import-from #:com.andrewsoutar.cl-wayland-client/core #:version)
  (:export
   ;; the WM and its state, for the layers above and the REPL
   #:wm #:*wm* #:wm-minter #:wm-windows #:wm-rendered-layers
   #:wm-locked-p #:wm-river-locked-p #:wm-finished-p #:wm-running-p #:wm-thread
   #:wm-started #:wm-river-session #:wm-restored-p #:wm-config-loaded #:clock-instant #:motion-instant
   #:wm-pending-restore #:wm-held-p #:wm-on-restore-failed #:wm-on-ready
   #:wm-quiet-adoption-p
   #:wm-published-state #:wm-state-subscribers #:wm-actors #:note-actor
   ;; the atomic scope: what a unit owns, and its image
   #:define-owned-slots #:owned-classification #:wm-image #:restore-image
   #:call-atomically #:call-unit #:at-commit #:*scope* #:own-global
   #:wm-display
   #:wm-display-name #:wm-manager #:wm-mailbox #:wm-project-host #:wm-gate #:wm-seats #:wm-outputs
   #:wm-global-binder #:wm-wakes #:wake-at #:call-at #:wm-lock-attempt
   ;; orrery's own message on screen
   #:show-message #:*message-seconds*
   #:wm-xkb-bindings #:wm-axis-bindings #:wm-activation-manager #:wm-layer-shell
   #:wm-workspace-manager #:wm-idle-notifier #:wm-viewporter
   #:wm-single-pixel-buffers #:wm-compositor #:wm-shm
   ;; chrome: buffer release (river) and teardown (session)
   #:release-buffer #:destroy-all-chrome
   ;; the cell: one tree, its floating list, its latest plan and its camera
   #:cell #:presented-cell #:showing-cell #:focusable-cell #:cell-tree #:cell-plan #:cell-camera #:edit-tree
   #:edited-tree
   #:store-edited-trees #:*rules* #:*default-rule*
   #:cell-windows #:cell-floating #:cell-holds-window-p #:cell-suppressed-windows
   #:floating-box #:edit-floating #:cell-guests #:cell-displacement
   #:cell-shown-embeds #:cell-to-embed #:showing-embed #:holding-cell #:cell-holding-tree
   #:edit-holding-tree #:fellow-windows
   #:shown-suppressed-windows
   #:float-item #:unfloat-item #:add-floating #:edit-marks
   ;; contexts: the WM's most recently used list, its sequence, its overlays,
   ;; and its names
   #:context #:context-id #:context-name #:context-policy
   #:context-cell #:cells-of #:context-windows #:context-embeds #:context-holds-window-p
   #:context-new-window-policy #:context-blank-p #:context-role
   #:context-floats-shown-p #:context-style-changes #:context-style
   #:context-extension-record #:merge-context-attributes #:check-wm-thread
   #:current-context #:shared-context #:context-sequence #:context-position
   #:recent-contexts #:trailing-context
   #:wm-cells
   ;; monitors: the displays, last used first
   #:monitor #:monitor-id #:monitor-description #:monitor-connector #:monitor-output
   #:monitor-held-context #:monitor-host #:monitor-current-pad #:monitor-pad-shown-p
   #:monitor-pad-summoner #:monitor-by-id #:wm-monitors #:add-monitor #:use-monitor
   #:settle-monitors
   #:would-show-p #:landing-monitor #:landing-cell #:cell-with-window
   #:focused-monitor #:monitor-rects #:monitor-context #:monitor-area #:monitor-rect #:cut-rect
   #:several-connected-p #:embed-caption
   #:find-context #:context-by-id #:all-contexts #:wm-overlays #:pinned-context
   #:check-pad-name #:ensure-pad #:summon-pad #:bring-pad #:pad-monitor
   #:pad-shown-p #:shown-pad
   #:wm-copied-windows #:wm-copied-context-id #:wm-copied-monitor-id
   #:tier-shown-p #:reveal-float
   ;; a window claim: one-shot admission of the next matching new window, and
   ;; the callback a pad's launch registers
   #:add-window-claim #:window-claim-by-key #:window-claim-pending-p
   #:*activation-wait*
   #:remove-window-claim #:pad-arrival
   #:window-activation-requested #:window-sized #:mint-activation-token
   #:check-sequence-member #:sequence-context-p #:pad-context-p #:wm-pads
   #:context-layers
   ;; the display: the tiers the shown cells give, composed when read
   #:cell-layers #:cell-layer-windows #:cell-tiers #:held-windows #:window-outputs #:owned-windows
   #:focusable-windows #:windows-in-sight #:minimise-item #:restore-item #:client-minimises
   #:overlay-context-p #:overlay-cell-p #:overlay-description
   #:shown-cells #:shown-layers #:display-cells #:wm-tiers
   #:window-contexts #:window-cells #:cell-context #:cell-monitor
   #:attachable-p #:check-attachable
   #:orphans
   #:arrival-cell #:attach-to-context #:attach-to-cell #:cell-tile-p
   #:detach-from-context #:detach-from-cells #:move-window-to-cell #:move-items-to-cell
   #:move-float-to-cell #:detach-held #:leaving-box #:moved-container-selection
   #:lift-box #:toggle-floating-in-cell #:float-from-embed
   #:attach-embed #:detach-embed
   #:last-visited-context
   #:tidy-contexts #:check-switch #:refuse-switch #:switch-to-context
   #:release-hold #:name-context #:swap-contexts
   #:remove-context
   ;; the style evaluations read
   #:*style* #:default-style
   #:*cursor-theme*
   #:*new-window-policy* #:*new-window-floats-p* #:dialog-p
   ;; the cell's insertion hint, a plan evaluated without storing it, and the
   ;; display plan with its zoom
   #:set-hint #:clear-hint #:pending-split #:fresh-plan #:display-plan
   ;; windows
   #:make-window #:announce-window #:window-by-id #:attachable-windows
   #:window-classifications
   #:windows-with-attribute #:window-id #:window-proxy
   #:window-width #:window-height #:window-size #:window-min-size
   #:window-min-width #:window-min-height #:window-parent
   #:window-closed-p #:window-new-p #:window-title #:window-app-id #:window-label
   #:window-of-app-p
   #:window-fullscreen-requested-p #:window-maximize-requested-p
   #:window-informed-zoom #:window-proposed-p #:window-clipped-p #:window-zoom-requested-p
   #:window-attributes #:write-window-attributes #:window-attribute
   #:window-identifier
   #:window-pid #:windows-of-process
   ;; the float box edits a resize goes through, and the floor they keep
   #:resized-float-box #:stretched-float-box
   ;; the client requests orrery honours, and the state they record
   #:*client-maximize* #:client-requests #:forget-output
   ;; seats and their focus
   #:make-seat #:seat-proxy #:seat-keymap #:seat-removed-p #:current-seat
   #:seat-history #:switch-occurrences #:seat-focus #:call-with-selection #:seat-focus-history #:take-focus #:user-focus
   #:monitor-focus #:focus-monitor
   #:seat-monitor #:active-cell #:keyboard-focus #:shown-focus #:commit-pending #:primary-seat
   #:click-focus #:seat-drag
   #:previous-window #:remember-window #:request-close
   #:*root-keymap* #:mark-seat-removed #:forget-sent-focus
   #:seat-selection #:seat-selecting-p #:seat-stored-history #:seat-stored-cell
   #:seat-owned-history #:reach-origin
   #:seat-sent-cursor-theme
   ;; modes: the effective keymap, transitions and the pending switch
   #:*cancel-keys* #:seat-mode-keymap #:seat-active-keymap
   #:enter-mode #:leave-mode #:end-gesture #:discard-pending #:leave-every-mode #:unbound-key
   #:modifiers-changed #:held-modifiers #:alt-held-p #:step-switch #:enter-keymap #:leave-keymap
   ;; binding presses
   #:press-binding #:scroll-binding #:stop-scroll
   #:*scroll-threshold* #:*scroll-cooldown* #:*double-click-interval*
   ;; the drag session: a press starts it, river's events step and finish it
   #:start-drag #:drag-step #:drag-finish #:end-drag #:settle-drags
   ;; outputs
   #:make-output #:output-proxy #:output-x #:output-y #:output-width
   #:output-height #:output-layer-output #:output-non-exclusive-area
   #:output-wl-output #:output-identity
   #:described-wl-output #:pending-connector #:pending-description
   ;; the manage and render steps
   #:manage #:render
   ;; classifiers: the form, the registry and the derivation
   #:defclassifier #:*classifier-budget* #:*classifiers* #:register-classifier
   #:registered-classifiers #:classifier-enabled-p #:classifier-name
   #:classifier-documentation #:classifier-function #:classifier-failure
   #:classifier-worst-time #:classifier-overruns #:classifier-overrun
   #:classify-windows #:derivation #:derivation-values #:derivation-sources
   ;; ending the session, from a manage sequence
   #:end-session #:request-exit #:send-exit-session #:version-at-least-p
   #:release-proxy #:exit-session-supported-p #:exit-session-unsupported-text
   ;; the manage sequence's own request, and its guards
   #:send-manage-dirty #:send-manage-request
   ;; the restore: what a saved state asks of the WM
   #:settle-restore #:release-restore #:build-restore #:install-restore
   #:greet-window
   ;; the publish point: what a sequence hands its subscribers
   #:restore-unsettled-p #:add-state-subscriber #:remove-state-subscriber
   #:state-snapshot #:state-run #:publish-state #:*linger-margin*
   ;; idleness: the timeout, what a seat keeps, and what river's events record
   #:*idle-timeout* #:seat-idleness #:seat-idle-notification
   #:reconcile-idle-notifications #:record-idleness #:idle-notification-timeout
   ;; test hooks: used only by the tests
   #:make-cell #:replan #:arrange #:cell-remove-windows #:expect-departure
   #:place-in-cell #:entry-position #:window-arrived #:add-context
   #:forget-cell-windows #:cell-hint #:take-hint #:evaluate-cell #:plan-inputs #:cell-forest
   #:suppressed-in-p
   #:wm-drawn-strips #:wm-tile-drag-since-render-p #:cell-offset
   #:write-float-box
   #:seat-bindings #:forget-occurrences #:*seat* #:*press* #:paint #:text-width
   #:seat-switch #:seat-pending #:pending-candidate #:pending-subject #:seat-gesture #:seat-modifiers #:seat-watched #:seat-known #:seat-pressed-modifiers #:seat-pointer-position
   #:seat-shell-interaction #:record-press #:seat-eating-p #:seat-xkb-seat #:reconcile-xkb-seats
   #:reconcile-cursor-themes
   ;; the chrome pointer: its seat slots, proxy, button state and press
   #:seat-wl-seat #:seat-wl-pointer #:seat-chrome-buttons #:seat-chrome-press
   #:chrome-pointer #:chrome-pointer-surface #:chrome-pointer-position
   #:chrome-press #:chrome-press-surface #:chrome-press-position
   #:chrome-press-instant #:chrome-press-release-instant #:chrome-press-consumed-p
   #:chrome-button #:retire-chrome-pointer #:take-chrome-pointer
   #:release-chrome-pointer
   #:reap-removed-seats
   #:seat-layer-seat #:seat-layer-focus #:seat-keyboard-window
   #:reconcile-layer-seats #:send-focus
   #:reconcile-layer-outputs #:reconcile-workspaces #:activation-work
   #:wm-stopping #:leave-for-stop #:cancel-eating #:wm-exit-requested
   #:wm-chrome #:wm-unmapped #:prepare-buffer #:emit-buffer #:record-chrome
   #:apply-chrome #:act-on-presses #:destroy-window-chrome
   #:chrome-surface #:make-chrome-surface #:chrome-surface-item
   #:chrome-surface-surface #:chrome-surface-role #:chrome-surface-node
   #:chrome-surface-buffer #:chrome-surface-retired
   #:buffer #:make-buffer #:buffer-proxy #:buffer-pool #:buffer-fd
   #:buffer-pointer #:buffer-size #:buffer-released-p)
  (:documentation "L2: WM state, seats, and the manage and render steps."))

(defpackage #:orrery.river
  (:use #:cl
        #:orrery.foreign
        #:orrery.model
        #:orrery.wm
        #:com.andrewsoutar.cl-wayland-client
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-layer-shell-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-axis-bindings-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-workspace-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-activation-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/staging/ext-idle-notify/ext-idle-notify-v1)
  (:import-from #:com.andrewsoutar.cl-wayland-client/core
                #:wayland-proxy #:dispatch-wayland-event)
  (:export #:skip-event #:request-ready)
  (:documentation "L3: thin adapters from river protocol events to WM state."))

(defpackage #:orrery.session
  (:use #:cl
        #:orrery.foreign
        #:orrery.model
        #:orrery.wm
        #:orrery.river
        #:com.andrewsoutar.cl-wayland-client
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-layer-shell-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-axis-bindings-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-workspace-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-activation-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/viewporter/viewporter
        #:com.andrewsoutar.cl-wayland-client.protocol/staging/single-pixel-buffer/single-pixel-buffer-v1
        #:com.andrewsoutar.cl-wayland-client.protocol/staging/ext-idle-notify/ext-idle-notify-v1)
  (:import-from #:com.andrewsoutar.cl-wayland-client/core #:version)
  (:export
   #:start #:stop #:refresh #:call-in-wm #:call-in-wm-if-running #:spawn
   #:post-to-manage
   #:spawn-environment #:proc-parent #:main #:run-session
   ;; for the commands layer only, off the facade
   #:program-on-path #:program-problem #:directory-text-p #:checked-argv
   #:program-unusable #:unusable-program #:unusable-why #:require-programs
   #:spawn-on-own-path
   #:not-running #:no-answer #:still-running #:*stranded-stop-hook*
   #:bind #:bind-keys #:unbind #:defkeymap #:*keymap-names*
   ;; the command table
   #:*command-table* #:defcommand #:defquery #:define-parameter-type
   #:answer #:current-command-table #:documentation-summary
   ;; the control socket
   #:*read-deadline* #:*write-deadline* #:*line-limit* #:*call-timeout* #:*join-floor*
   #:*subscriber-limit* #:*queue-limit*
   #:*start-step-hook*
   #:default-socket-path #:socket-path-problem #:directory-problem
   #:start-control-socket #:stop-control-socket #:remove-stale-control-socket
   #:stale-socket-p #:connect-outcome #:environment-socket-path
   #:control-server #:make-control-server #:control-server-path
   #:control-server-device #:control-server-inode #:control-server-listener
   #:control-server-thread #:control-server-lock #:control-server-subscribers
   #:connection-stream
   ;; the subscriber thread
   #:make-subscriber #:subscriber-server #:subscriber-socket
   #:subscriber-stream #:subscriber-queue #:subscriber-thread
   #:local-offset #:start-subscriber #:remove-subscriber
   #:state-queueing-subscriber #:listed-subscribers
   ;; the session's files in the runtime directory, its identity, and the store
   #:runtime-file-path #:default-state-path #:restart-store #:read-restart-state
   #:session-identity #:session-token
   ;; the whole start: restore what was saved, and the release that applies it
   #:start-restored #:release-restore-hold
   ;; the restart state's file, the report about it, and the saver
   #:write-restart-state #:report-restart-state #:restart-text-problem
   #:restart-text-refused #:start-saver #:stop-saver #:saver-subscriber
   #:saver-set-aside
   ;; the project registry's host; its three paths are on the facade
   #:*project-registry-file* #:*project-json-export-file*
   #:*project-toml-export-file* #:use-default-project-paths
   #:request-project-load #:project-status
   ;; what the user is told
   #:report-to-user #:*notification-wait*
   #:*show-context-name* #:context-name-subscriber
   ;; locking the session
   #:request-lock #:*lock-wait*
   #:make-project-host
   ;; skipping WM errors
   #:*skip-wm-errors* #:recent-errors #:*error-log* #:make-error-log
   #:skipped-error-condition #:skipped-error-backtrace #:skipped-error-time
   #:skipped-error-report #:skipped-error-kind
   ;; test hooks: used only by the tests
   #:call-unwound #:update-keymap #:register-keymap #:skipping-debugger-hook #:session-report
   #:call-with-wm-errors-skipped #:load-init-file
   #:with-definition-lock #:*definition-stage-hook*
   #:slynk-port #:start-slynk)
  (:documentation "L4: the WM thread and the runtime API other threads use."))

(defpackage #:orrery.commands
  (:use #:cl
        #:orrery.foreign
        #:orrery.model
        #:orrery.wm
        #:orrery.river
        #:orrery.session)
  (:import-from #:alexandria #:if-let #:when-let #:when-let*)
  ;; the ORPHANS query, beside orrery.wm's function of that name
  (:shadow #:orphans)
  (:export
   #:spawn-terminal #:toggle-bar #:close-window #:exit-session #:quit
   ;; the application roles
   #:*file-manager* #:*editor* #:*terminal* #:open-terminal
   #:foot-terminal #:ghostty-terminal #:kitty-terminal
   #:open-project-editor #:open-project-files #:edit-projects
   ;; shell commands
   #:define-shell-commands #:raise-volume #:lower-volume #:toggle-mute
   #:toggle-mic-mute #:toggle-playback #:previous-track #:next-track
   #:raise-brightness #:lower-brightness #:lock-session #:toggle-display-power
   #:screenshot-area #:screenshot
   #:toggle-control-center #:toggle-notifications #:toggle-dnd #:toggle-clipboard
   #:toggle-settings #:toggle-wallpaper #:reset-mic-volume
   ;; focus
   #:focus-last #:focus-next #:focus-previous
   ;; the switcher and passthrough
   #:switch-window #:switch-next #:switch-previous
   #:*switcher-keymap* #:*passthrough-keymap*
   #:split-mode #:group-mode #:resize-mode #:shape-mode #:selection-mode
   #:layout-rule-mode #:shell-mode #:root-keys-mode #:project-mode
   #:focus #:focus-left #:focus-right #:focus-up #:focus-down
   ;; reach (SL-041)
   #:reach #:reach-left #:reach-right #:reach-up #:reach-down #:*reach-keymap*
   ;; the toggles, and focus across the layers
   #:toggle-fullscreen #:toggle-maximized #:toggle-floating
   #:toggle-selection-floating
   #:focus-other-layer #:toggle-pinned-focus
   ;; tree edits
   #:swap-next #:swap-previous #:promote #:demote #:unwrap #:cycle-rule #:set-rule
   #:cycle-root-rule #:toggle-share #:strip #:select-parent #:select-child
   #:focus-next-sibling #:focus-previous-sibling
   #:rotate-next #:rotate-previous #:mirror #:equalise #:adjust-left-max
   #:*entry-policy* #:move #:move-left #:move-right #:move-up #:move-down
   #:join #:join-left #:join-right #:join-up #:join-down
   #:split #:split-left #:split-right #:split-up #:split-down
   #:group #:group-left #:group-right #:group-up #:group-down
   #:start-span #:span-forward #:span-backward #:group-span #:apply-rule
   #:cancel-span
   ;; resizing
   #:*resize-step* #:move-edge #:grow-left #:grow-right #:grow-up #:grow-down
   #:shrink-left #:shrink-right #:shrink-up #:shrink-down
   #:*column-width-presets* #:cycle-column-width #:*share-presets* #:cycle-share
   #:drag-resize #:drag-under-pointer #:swap-last
   ;; contexts
   #:focus-output #:move-to-output #:carry-to-output
   #:toggle-hold #:*jump-behind-hold*
   #:switch-context #:rename-context #:close-context
   #:attach-window #:detach-window #:move-window #:transfer-window
   #:focus-window
   #:raise-or-run
   #:previous-context #:next-context
   #:move-to-context #:move-to-previous-context #:move-to-next-context #:carry-to-context
   #:carry-to-previous-context #:carry-to-next-context
   #:attach-to-previous-context #:attach-to-next-context
   #:last-context #:attach-orphans #:pick-orphan
   #:copy-windows #:cut-windows #:paste-windows #:paste-embed #:embed-context
   #:pick-window-panel #:pick-context-panel #:pick-send-panel #:pick-embed-panel
   #:pick-tree-panel
   #:toggle-launcher #:open-session-panel
   #:swap-context-next #:swap-context-previous #:prompt-rename-context
   #:pick-command
   #:set-window-attributes #:set-context-attributes
   ;; the context and output queries
   #:contexts #:context-attributes #:outputs
   ;; the classifier query
   #:classifiers
   ;; the project registry
   #:reload-project-registry #:project-registry-status
   ;; contexts and projects
   #:current-project-id #:current-project #:current-project-root
   #:current-working-directory
   #:available-projects #:project-association #:project-contexts
   #:inspect-project #:associate-project #:associate-project-to #:clear-project
   #:setup-project-context #:create-project-context #:visit-project-context
   #:visit-project
   ;; the file picker
   #:*project-file-source* #:*file-actions* #:default-file-actions
   #:find-project-file #:file-actions #:act-on-file
   ;; tiers
   #:show-tier #:hide-tier #:toggle-show-tier
   #:pin #:unpin #:pin-window
   ;; minimising
   #:minimise #:minimise-tier #:restore-last #:detach-minimised
   ;; pads
   #:pad-definition #:*pads* #:*default-pad-box* #:define-pad
   #:send-to-pad #:carry-to-pad #:show-pad #:hide-pad #:toggle-show-pad
   ;; the style
   #:set-style #:toggle-gaps #:toggle-title-bars)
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
   #:start #:stop #:refresh #:call-in-wm #:spawn #:*wm* #:main
   #:not-running #:no-answer #:still-running
   #:start-control-socket #:stop-control-socket
   ;; where the project registry reads and writes
   #:*project-registry-file* #:*project-json-export-file*
   #:*project-toml-export-file*
   ;; what is shown on screen
   #:*show-context-name*
   #:recent-errors #:skipped-error-condition #:skipped-error-backtrace
   #:skipped-error-time #:skipped-error-report #:skipped-error-kind
   ;; command authoring
   #:defcommand #:defquery #:refuse
   ;; keymaps
   #:bind #:bind-keys #:unbind #:defkeymap #:*root-keymap* #:parse-key #:invalid-key
   ;; modes
   #:enter-keymap #:leave-keymap #:*cancel-keys* #:entered-keymap
   ;; rules
   #:share-h #:run-h #:share-v #:master-stack #:grid #:overlay #:tabbed #:accordion
   #:placement
   #:rule-params #:rule-params-key #:container-with-param
   #:rule-defaults #:rule-default
   #:rect #:rect-x #:rect-y #:rect-width #:rect-height #:split-weighted
   #:rule-traits #:make-rule-traits #:rule-traits-with #:rule-traits-axis
   #:rule-traits-transparent-p #:rule-traits-move-edge #:rule-traits-step
   #:rule-traits-beside #:rule-traits-entry #:rule-traits-cross-rule
   #:rule-traits-mirror
   #:rule-traits-reserve #:rule-traits-style-params
   #:rule-traits-root-only-p #:rule-traits-child-insets
   #:rule-axis #:axis-step
   #:entry-predecessor
   ;; the default direction handlers, for a handler that falls back (DEC-292)
   #:default-move-edge #:default-step #:default-beside #:default-entry
   ;; styles: a reader for every slot SET-STYLE can set (DEC-293)
   #:*style* #:*cursor-theme* #:make-style #:make-ring #:ring-width
   #:ring-focused #:ring-unfocused
   #:ring-reserved-p #:style-inner-gap #:style-padding #:style-rings
   #:style-bar-height #:style-title-bars #:style-dialog-title-bars
   #:style-tab-focused
   #:style-tab-active #:style-tab-inactive #:style-bar-focused
   #:style-bar-active #:style-bar-inactive #:style-bar-minimised
   #:style-bar-border
   #:style-font-family #:style-font-size
   #:style-selection-width #:style-selection-colour #:style-pad-dim
   #:style-split-width #:style-split-colour
   #:style-float-offset #:style-float-margin #:style-float-shadow
   #:style-inner-border #:style-outer-border #:style-container-border
   #:style-embed-border
   #:style-nested-gap #:style-strip-centre #:style-strip-centre-fitting #:style-with
   #:style-title-badge #:style-layout-icons #:style-icon-size #:style-pinned #:style-classified #:pinned-style
   #:*layout-icons*
   ;; reading a rule's children and a plan, and moving edges
   #:child-item #:child-weight #:container-rule #:container-children
   #:container-params #:placement-rect #:placement-visible-p #:plan-placement
   #:clamp-transfer #:trade-weight
   ;; the cell
   #:presented-cell #:showing-cell #:cell-tree #:cell-plan #:edit-tree #:*rules*
   #:*default-rule* #:*new-window-policy* #:*scroll-threshold* #:*scroll-cooldown* #:*linger-margin*
   #:*idle-timeout*
   #:*double-click-interval*
   ;; tree edits, for EDIT-TREE at the REPL
   #:container #:child #:tree-windows #:tree-set-rule #:tree-set-param
   #:tree-clear-param
   ;; read-only WM state, for the REPL and tests
   #:wm-windows #:window-width #:window-height
   #:window-app-id #:window-title #:window-parent
   ;; which new windows float
   #:*new-window-floats-p* #:dialog-p #:window-of-app-p
   ;; contexts
   #:current-context #:find-context #:context-new-window-policy #:pinned-context
   #:checked-merge-attributes #:trailing-context #:sequence-context-p
   #:ensure-pad #:summon-pad #:pad-shown-p #:shown-pad
   #:tier-shown-p #:reveal-float
   #:add-window-claim #:window-claim-pending-p #:remove-window-claim
   #:windows-with-attribute #:*activation-wait*
   ;; classifiers
   #:defclassifier #:window-attribute #:*classifier-budget*
   .
   ;; every name the commands layer exports: a command is defined, exported
   ;; from its layer, and so is in the facade
   #.(loop for symbol being the external-symbols of '#:orrery.commands
           collect (symbol-name symbol)))
  (:documentation
   "The REPL API: the facade over the layer packages, with no code of its own.

The tree, its rects and the plan are values. The readers (cell-tree,
cell-plan, container-children, container-params) return stored structure
shared with the cell: read it, never modify it; change the tree only through
edit-tree.

A container's params are a plist of entries, one per rule that has used the
container, each keyed by the rule's name as a keyword (master-stack gives
:master-stack) and holding that rule's own params plist, its stored entry: no
rule reads a key another rule wrote. container-params returns every entry, and
the :own-root ones in which a display without tiles keeps its own rule and
params while it shows the layout of one that is away. The
:params argument of container is that stored value, so the flat form
(:ratio 1/3) is a type error.

A param's value comes from the first of three that has the key, a nil included:
the container's stored entry, what the rule derives from the style, and the
rule's defaults. rule-params reads the stored entry over the defaults; only the
params a rule is called with hold what comes from the style too.
\(rule-defaults 'run-h) answers the defaults of a rule: read what it answers,
never modify it. (setf (rule-default 'run-h :width) 1/3) sets one, and
\(setf rule-defaults) replaces all of a rule's with a plist; each keeps a float
as a rational. A rule of your own that calls a built-in one takes its traits
and, as they are at that moment, its defaults:
\(setf (rule-defaults 'thirds) (rule-defaults 'run-h)). Without them it fails
where it needs a param its container does not store. One whose reserve is
tab-reserve needs a :bar-height, as :style-params 'bar-params gives it (both names are
exported by orrery.model).

container-with-param stores one param of a container's rule, the default's own
value too, which then stays when the default changes. tree-set-param does so in
a tree, and tree-clear-param removes a stored param, so that the style or the
default applies again. A step handler that reorders its container's children
answers (:replace CHILDREN), or (:replace CHILDREN KEY VALUE ...) to store
params as well, a VALUE of :default removing the stored one; anything but pairs
after CHILDREN is an error.

A new context's root takes *default-rule*, and *rules* is only what cycle-rule
steps through. The first context and the pinned one are made before the init file
loads: unless a saved state replaces them, their roots take the default it sets,
or keep what it gave them. A container restored after its rule has gone takes the default too; below a
root, a root-only default gives way to the share along its axis.

Pick up code changes by reloading orrery, never a protocol system: reloading
the protocol would regenerate bindings the running WM holds proxies for.
Reloading orrery resets the root keymap to its defaults and drops any
bindings made from the REPL.

A scrolling strip: (set-rule 'run-h :root) makes each child of the cell's root a
column of the full height, laid left to right from the root's left edge and
running on past it. A column is as wide as the width set on it, a fraction of the
viewport, or else the root's :width, and is shown at most 2 viewports wide. :width
and :margin (the pixels the camera keeps inside the viewport's edge) are params of
the root; where it stores none, run-h's defaults apply:

  (set-rule 'run-h :root)
  (edit-tree (presented-cell)
             (lambda (tree) (tree-set-param tree :root :width 1/3)))

Where the camera rests is two more params of the root. :centre is :never (when
unset) for following the focus to the edge it crossed, :always for centring the
focused column, or :on-overflow for centring it only when it and its neighbour on
the side the focus came from cannot share the viewport. :centre-fitting t centres
a strip that fits. Centring may show space beyond the strip's ends. Every strip
takes the two from the style's :strip-centre and :strip-centre-fitting unless its
root sets its own:

  (set-style :strip-centre :on-overflow :strip-centre-fitting t)
  (edit-tree (presented-cell)
             (lambda (tree) (tree-set-param tree :root :centre :always)))

When the strip scrolls to follow the focus, it slides. Two more params of the root,
set the same way, say how: :duration, in milliseconds (0 for no slide), and
:easing, such as :cubic-out or :linear. Each has a default of run-h.

The resize commands, such as grow-right, change a column's width.
cycle-column-width steps the focused column through *column-width-presets*, or
through the root's :widths when it has them. A :widths of nil turns the command
off for that strip:

  (edit-tree (presented-cell)
             (lambda (tree) (tree-set-param tree :root :widths '(1/4 1/2))))

Another param of the root, :column-rule, is the rule of a column made by putting
something above or below a child of the strip, as a split or an edge drop does, or
by joining a window with the one beside it. It is a default of run-h too:
\(setf (rule-default 'run-h :column-rule) 'tabbed) sets it for every strip. A
stored nil gives share-v, not the default: tree-clear-param is the way back. A
root-only rule falls back to share-v. A change affects only the columns made after
it. For one strip:

  (edit-tree (presented-cell)
             (lambda (tree) (tree-set-param tree :root :column-rule 'tabbed)))

With the context's new-window policy :last, a new window joins the strip's
end. run-h is allowed only at a cell's root: set-rule and group refuse it,
with a warning, anywhere else, and cycle-rule never offers it there.

minimise shrinks the focused window, or what is selected, to its bar, and
minimise-tier the layer the keyboard is in; restore-last opens the one used last, and
detach-minimised takes every minimised window out of the context.

Start a fresh Lisp image once, after this split lands: an image that loaded
the old single orrery package holds symbols such as orrery::start that
conflict with the layer packages' symbols of the same names when the new
facade is defined.

Start a fresh Lisp image once more after SL-004 lands: it changes the layouts
of the structs rule-traits and cell, so a running image cannot be reloaded
across it.

Start a fresh Lisp image once more after SL-005 lands: it changes the layouts
of the structs rule-traits, window and the cell's plan, so a running image
cannot be reloaded across it.

Start a fresh Lisp image once more after SL-007 lands: it changes the layout
of the cell's insertion hint, now a struct, so a running image cannot be
reloaded across it.

Start a fresh Lisp image once more after SL-009 lands: it adds a slot to the
structs container, window and cell, so a running image cannot be reloaded
across it.

Start a fresh Lisp image once more after SL-015 lands: it adds a slot to the
struct window, so a running image cannot be reloaded across it.

Start a fresh Lisp image once more after SL-020 lands: it adds a slot to the
struct rule-traits, so a running image cannot be reloaded across it.

Start a fresh Lisp image once more after SL-019 lands: it changes the stored
shape of a container's params and adds a slot to the struct rule-traits, so a
running image's trees do not match and it cannot be reloaded across it.

Start a fresh Lisp image once more after SL-029 lands: it adds a slot to the
struct context and to the class wm, so a running image cannot be reloaded across
it.

Start a fresh Lisp image once more after SL-034 lands: it adds a slot to the
struct child, so a running image cannot be reloaded across it.

Start a fresh Lisp image once more after SL-037 lands: START makes the thread
that moves a strip as it slides, so in a running image reloaded across it a strip
would stop at the first frame of each slide.

Start a fresh Lisp image once more after SL-036 lands: it adds slots to the structs
rule-traits, style, plan, placement, window, seat and drag, so a running image cannot be
reloaded across it.

Start a fresh Lisp image once more after IMP-064 lands: START binds the global
that wheel bindings need, so in a running image reloaded across it wheels do
nothing.

Start a fresh Lisp image once more after IMP-205 lands: it adds slots to the struct
style, so a running image cannot be reloaded across it.

Start a fresh Lisp image once more after SL-046 lands: it adds a slot to the struct
rule-traits, so a running image cannot be reloaded across it."))
