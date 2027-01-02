;;;; orrery.asd

(defsystem "orrery"
  :description "A tiling window manager for the river compositor."
  :version "0.1.0"
  :license "GPL-3.0-or-later"
  :depends-on ("alexandria"
               "cffi"
               "sb-bsd-sockets"
               "sb-introspect"
               "sb-posix"
               "com.inuoe.jzon"
               "orrery/projects"
               "com.andrewsoutar.cl-wayland-client"
               "com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1"
               "com.andrewsoutar.cl-wayland-client.protocol/stable/river-layer-shell-v1"
               "com.andrewsoutar.cl-wayland-client.protocol/stable/river-axis-bindings-v1"
               "com.andrewsoutar.cl-wayland-client.protocol/stable/river-workspace-v1"
               "com.andrewsoutar.cl-wayland-client.protocol/stable/river-activation-v1"
               "com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1"
               "com.andrewsoutar.cl-wayland-client.protocol/stable/viewporter/viewporter"
               "com.andrewsoutar.cl-wayland-client.protocol/staging/single-pixel-buffer/single-pixel-buffer-v1"
               "com.andrewsoutar.cl-wayland-client.protocol/staging/ext-idle-notify/ext-idle-notify-v1")
  :pathname "src/"
  :serial t
  :components ((:file "packages")
               (:module "foreign"
                :serial t
                :components ((:file "xkb")
                             (:file "cairo")
                             (:file "shm")
                             (:file "statx")))
               (:module "model"
                :serial t
                :components ((:file "lists")
                             (:file "geometry")
                             (:file "camera")
                             (:file "icon")
                             (:file "style")
                             (:file "rule")
                             (:file "rule-defaults")
                             (:file "side")
                             (:file "ids")
                             (:file "process")
                             (:file "tree")
                             (:file "displacement")
                             (:file "selection")
                             (:file "builtin-rules")
                             (:file "resize")
                             (:file "plan")
                             (:file "animation")
                             (:file "display")
                             (:file "gesture")
                             (:file "drag")
                             (:file "chrome")
                             (:file "drop")
                             (:file "neighbour")
                             (:file "monitor")
                             (:file "direction")
                             (:file "contain")
                             (:file "mailbox")
                             (:file "handoff")
                             (:file "wakes")
                             (:file "lock")
                             (:file "stop")
                             (:file "gate")
                             (:file "keys")
                             (:file "scroll")
                             (:file "keymap")
                             (:file "focus-history")
                             (:file "mode")
                             (:file "switch")
                             (:file "reconcile")
                             (:file "control")
                             (:file "attributes")
                             (:file "restart-state")
                             (:file "events")))
               (:module "wm"
                :serial t
                :components ((:file "proxies")
                             (:file "paint")
                             (:file "scope")
                             (:file "classifiers")
                             (:file "cell")
                             (:file "wm")
                             (:file "chrome")
                             (:file "seat")
                             (:file "context")
                             (:file "monitor")
                             (:file "embeds")
                             (:file "tiers")
                             (:file "departures")
                             (:file "pads")
                             (:file "tier-visibility")
                             (:file "membership")
                             (:file "claims")
                             (:file "displacement")
                             (:file "workspaces")
                             (:file "mode")
                             (:file "bindings")
                             (:file "drag")
                             (:file "restore")))
               (:module "river"
                :components ((:file "river")))
               (:module "session"
                :serial t
                :components ((:file "skipping")
                             (:file "programs")
                             (:file "client-environment")
                             (:file "session")
                             (:file "wake-service")
                             (:file "command-table")
                             (:file "runtime-files")
                             (:file "control")
                             (:file "subscribers")
                             (:file "restart-state")
                             (:file "saver")
                             (:file "keymaps")
                             (:file "reports")
                             (:file "lock")
                             (:file "projects")
                             (:file "main")))
               (:module "commands"
                :components ((:file "outputs")
                             (:file "commands" :depends-on ("outputs"))
                             (:file "queries" :depends-on ("commands"))
                             (:file "tiers" :depends-on ("commands"))
                             (:file "minimise" :depends-on ("commands"))
                             (:file "pads" :depends-on ("commands" "tiers"))
                             (:file "projects" :depends-on ("commands" "queries"))
                             (:file "applications" :depends-on ("commands" "projects"))
                             (:file "file-actions"
                              :depends-on ("commands" "queries" "projects" "applications"))
                             (:file "keymaps"
                              :depends-on ("commands" "tiers" "minimise" "applications")))))
  :in-order-to ((test-op (test-op "orrery/tests"))))

(defsystem "orrery/projects"
  :description "The shared project library: declarations, identity, resolution."
  :depends-on ("com.inuoe.jzon" "bordeaux-threads")
  :pathname "projects/"
  :serial t
  :components ((:file "packages")
               (:file "paths")
               (:file "project")
               (:file "registry")
               (:file "checkouts")
               (:file "declarations")
               (:file "exports")
               (:file "staging")
               (:file "reload")
               (:file "command"))
  :in-order-to ((test-op (test-op "orrery/projects-tests"))))

(defsystem "orrery/projects-tests"
  :description "The project library's tests, in an image without Orrery."
  :depends-on ("orrery/projects" "fiveam")
  :pathname "projects/t/"
  :serial t
  :components ((:file "packages")
               (:file "fixtures")
               (:file "system")
               (:file "declarations")
               (:file "paths")
               (:file "relations")
               (:file "snapshots")
               (:file "exports")
               (:file "reload")
               (:file "publication")
               (:file "checkouts"))
  :perform (test-op (o c) (symbol-call :orrery.projects/tests :run-tests)))

(defsystem "orrery/layers"
  :description "The layer check: upward package references and qualified names."
  :pathname "scripts/"
  :components ((:file "layers")))

(defsystem "orrery/tests"
  :description "Unit tests: no compositor needed."
  :depends-on ("orrery" "orrery/layers" "fiveam"
               "com.andrewsoutar.cl-wayland-client.generator"
               ;; a bar's side of workspaces, for t/workspaces-headless.lisp
               "com.andrewsoutar.cl-wayland-client.protocol/staging/ext-workspace/ext-workspace-v1"
               ;; a virtual pointer, for t/fixtures/pointer.lisp
               "com.andrewsoutar.cl-wayland-client.protocol/unstable/wlr-virtual-pointer-unstable-v1"
               ;; an activating client, for t/fixtures/activating-client.lisp
               "com.andrewsoutar.cl-wayland-client.protocol/stable/xdg-shell/xdg-shell"
               "com.andrewsoutar.cl-wayland-client.protocol/staging/xdg-activation/xdg-activation-v1")
  :pathname "t/"
  :serial t
  :components ((:file "package")
               (:file "tree-literal")
               (:file "named-trees")
               (:module "fixtures"
                :serial t
                :components ((:file "faults")
                             (:file "native-interfaces")
                             (:file "globals")
                             (:file "waiting")
                             (:file "capabilities")
                             (:file "sides")
                             (:file "ids")
                             (:file "trees")
                             (:file "selections")
                             (:file "wm")
                             (:file "styles")
                             (:file "plans")
                             (:file "chrome")
                             (:file "drags")
                             (:file "drops")
                             (:file "keymaps")
                             (:file "requests")
                             (:file "rules")
                             (:file "random-trees")
                             (:file "answers")
                             (:file "command-table")
                             (:file "queries")
                             (:file "classifiers")
                             (:file "attributes")
                             (:file "claims")
                             (:file "launcher")
                             (:file "restart-state")
                             (:file "events")
                             (:file "directories")
                             (:file "stand-ins")
                             (:file "control-socket")
                             (:file "bounded-process")
                             (:file "stack")
                             (:file "mailbox")
                             (:file "publish")
                             (:file "saver")
                             (:file "restore")
                             (:file "displays")
                             (:file "commands")
                             (:file "floats")
                             (:file "embeds")
                             (:file "running-wm")
                             (:file "startable-session")
                             (:file "projects")
                             (:file "subscribers")
                             (:file "workspaces")
                             (:file "oracle")
                             (:file "processes")))
               (:file "workers")
               (:file "run-suite")
               (:file "directories")
               (:file "workers-test")
               (:file "noctalia")
               (:file "suite-time")
               (:file "layers")
               (:file "lists")
               (:file "geometry")
               (:file "camera")
               (:file "icon")
               (:file "style")
               (:file "rules")
               (:file "rule-defaults")
               (:file "ids")
               (:file "process")
               (:file "tree")
               (:file "selection")
               (:file "span")
               (:file "plan")
               (:file "animation")
               (:file "display")
               (:file "gesture")
               (:file "drag")
               (:file "drag-session")
               (:file "chrome")
               (:file "drop")
               (:file "paint")
               (:file "chrome-applier")
               (:file "direction")
               (:file "neighbour")
               (:file "monitor-model")
               (:file "displacement-model")
               (:file "properties")
               (:file "mailbox")
               (:file "handoff")
               (:file "stop")
               (:file "gate")
               (:file "keys")
               (:file "scroll")
               (:file "keymap")
               (:file "focus-history")
               (:file "mode")
               (:file "switch")
               (:file "seat")
               (:file "layer-shell")
               (:file "output-identity")
               (:file "idle")
               (:file "workspaces")
               (:file "cell")
               (:file "scope")
               (:file "classifiers")
               (:file "context")
               (:file "monitor")
               (:file "outputs")
               (:file "pads")
               (:file "claims")
               (:file "zoom")
               (:file "tiers")
               (:file "tier-visibility")
               (:file "context-style")
               (:file "commands")
               (:file "span-commands")
               (:file "floating-containers")
               (:file "embeds")
               (:file "pending-split")
               (:file "span-chrome")
               (:file "attributes")
               (:file "restart-state")
               (:file "events")
               (:file "restore")
               (:file "displacement")
               (:file "display-properties")
               (:file "float-boxes")
               (:file "control")
               (:file "subscribers")
               (:file "saver")
               (:file "reconcile")
               (:file "session")
               (:file "keymap-query")
               (:file "wake-service")
               (:file "lock")
               (:file "motion")
               (:file "skipping")
               (:file "init-file")
               (:file "project-host")
               (:file "projects")
               (:file "spawn")
               (:file "project-files")
               (:file "applications")
               (:file "file-actions")
               (:file "slynk")
               (:file "generator")
               (:file "proxies")
               (:file "flush"))
  :perform (test-op (o c) (symbol-call :orrery/tests :run-suite :unit)))

(defsystem "orrery/integration"
  :description "Drives orrery against a headless river and real foot windows."
  :depends-on ("orrery/tests")
  :pathname "t/"
  :components ((:file "fixtures/launch")
               (:file "fixtures/display-tools")
               (:file "headless" :depends-on ("fixtures/launch" "fixtures/display-tools"))
               (:file "arrangement" :depends-on ("headless"))
               (:file "shutdown" :depends-on ("headless"))
               (:file "cold-cache" :depends-on ("headless"))
               (:file "workspaces-headless" :depends-on ("headless"))
               (:file "chrome-headless" :depends-on ("headless" "fixtures/pointer"))
               (:file "lock-headless" :depends-on ("headless"))
               (:file "context-headless" :depends-on ("headless" "fixtures/pointer"))
               (:file "modes-headless" :depends-on ("headless"))
               (:file "projects-headless" :depends-on ("headless"))
               (:file "fixtures/two-displays" :depends-on ("headless"))
               (:file "outputs-headless"
                :depends-on ("headless" "fixtures/restart" "fixtures/two-displays"))
               (:file "session-script" :depends-on ("headless" "fixtures/restart"))
               (:file "control-headless" :depends-on ("headless" "fixtures/two-displays"))
               (:file "events-headless" :depends-on ("headless" "fixtures/two-displays"))
               (:file "fixtures/pointer" :depends-on ("headless"))
               (:file "pointer-headless" :depends-on ("headless" "fixtures/pointer"))
               (:file "fixtures/restart" :depends-on ("headless"))
               (:file "restart-headless"
                :depends-on ("headless" "fixtures/pointer" "fixtures/restart"))
               (:file "bindings" :depends-on ("headless" "fixtures/pointer"))
               (:file "drag-headless"
                :depends-on ("headless" "fixtures/pointer" "fixtures/activating-client"))
               (:file "pads-headless" :depends-on ("headless"))
               (:file "zoom-headless" :depends-on ("headless"))
               (:file "fixtures/activating-client" :depends-on ("headless"))
               (:file "spawn-headless"
                :depends-on ("headless" "fixtures/pointer" "fixtures/activating-client")))
  :perform (test-op (o c) (symbol-call :orrery/tests :run-suite :integration)))

(defsystem "orrery/external"
  :description "The integration tests that launch orrery, run against the executable
that ORRERY_EXECUTABLE names."
  :depends-on ("orrery/integration")
  :perform (test-op (o c) (symbol-call :orrery/tests :run-external)))
