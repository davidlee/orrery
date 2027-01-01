;;;; The keymaps orrery ships: the modes, then the root keymap. Loaded after every
;;;; command they name, since DEFKEYMAP warns of a target that does not exist yet.

(in-package #:orrery.commands)

(defkeymap (*switcher-keymap*
            :exit (:release "Super")
            :documentation "Step through windows; release Super to choose.")
  ("Super+Tab" switch-next)
  ("Super+Shift+Tab" switch-previous))

(defkeymap (*reach-keymap*
            :exit (:release "Super" "Alt")
            :documentation "Reach for a window; release Super or Alt to choose.")
  ("Super+Alt+Left" reach-left)
  ("Super+Alt+Right" reach-right)
  ("Super+Alt+Up" reach-up)
  ("Super+Alt+Down" reach-down))

(defkeymap (*passthrough-keymap*
            :exit :sticky :cancel nil :eat nil
            :documentation "Every other key goes to the window.")
  ("Super+Shift+Escape" leave-keymap))

(defkeymap (split-mode :documentation "Split towards a side.")
  ;; Super may still be held from the prefix
  ("Left" "Super+Left" split-left)
  ("Down" "Super+Down" split-down)
  ("Up" "Super+Up" split-up)
  ("Right" "Super+Right" split-right))

(defkeymap (group-mode :documentation "Group with the neighbour on a side.")
  ;; Super may still be held from the prefix
  ("Left" "Super+Left" group-left)
  ("Down" "Super+Down" group-down)
  ("Up" "Super+Up" group-up)
  ("Right" "Super+Right" group-right))

(defkeymap (resize-mode
            :exit :sticky :eat nil :through t
            :documentation "Grow or shrink the selection by its edges.")
  ("Left" grow-left)
  ("Down" grow-down)
  ("Up" grow-up)
  ("Right" grow-right)

  ("Shift+Left" shrink-left)
  ("Shift+Down" shrink-down)
  ("Shift+Up" shrink-up)
  ("Shift+Right" shrink-right))

(defkeymap (shape-mode
            :exit :sticky :through t
            :documentation "Reshape the selection's container: rotate, mirror, equalise, unwrap.")
  ;; Super may still be held from the prefix
  ("Right" "Down" "Super+Right" "Super+Down" rotate-next)
  ("Left" "Up" "Super+Left" "Super+Up" rotate-previous)
  ("m" mirror)
  ("e" equalise)
  ("o" pick-orphan)
  ("u" unwrap)
  ("period" (adjust-left-max 1))
  ("comma" (adjust-left-max -1)))

(defkeymap (selection-mode
            :exit :sticky :through t
            :documentation "Extend the selection over its siblings, then group them under a rule.")
  ("Escape" "Ctrl+g" cancel-span)
  ;; one letter per rule that is not root-only
  ("m" (group-span master-stack))
  ("h" (group-span share-h))
  ("v" (group-span share-v))
  ("o" (group-span overlay))
  ("t" (group-span tabbed))
  ("a" (group-span accordion))
  ;; Super may still be held from the prefix
  ("Right" "Down" "Super+Right" "Super+Down" span-forward)
  ("Left" "Up" "Super+Left" "Super+Up" span-backward))

(defkeymap (layout-rule-mode
            :documentation "Set the container's layout rule, or group a selected run under it.")
  ;; selection-mode's letters
  ("m" (apply-rule master-stack))
  ("h" (apply-rule share-h))
  ("v" (apply-rule share-v))
  ("o" (apply-rule overlay))
  ("t" (apply-rule tabbed))
  ("a" (apply-rule accordion))
  ;; run-h is allowed only at the root, so this acts there whatever is selected
  ("s" strip))

(defkeymap (shell-mode :documentation "One shell toggle, then back to root.")
  ;; Super may still be held from the prefix
  ("o" "Super+o" toggle-control-center)
  ("u" "Super+u" toggle-notifications)
  ("Shift+u" "Super+Shift+u" toggle-dnd)
  ("c" "Super+c" toggle-clipboard)
  ("comma" "Super+comma" toggle-settings)
  ("y" "Super+y" toggle-wallpaper)
  ("b" "Super+b" toggle-bar)
  ("m" "Ctrl+m" "Super+Ctrl+m" reset-mic-volume)
  ("l" "Super+l" "Super+Alt+l" lock-session)
  ("p" "Super+Ctrl+p" toggle-display-power))

(defkeymap (project-mode :documentation "Work on the context's project, then back to root.")
  ;; Super may still be held from the prefix
  ("e" "Super+e" open-project-editor)
  ("t" "Super+t" spawn-terminal)
  ("f" "Super+f" find-project-file)
  ("Shift+f" "Super+Shift+f" open-project-files)
  ("p" "Super+p" visit-project)
  ("Shift+p" "Super+Shift+p" edit-projects)
  ("r" "Super+r" reload-project-registry)
  ("a" "Super+a" associate-project)
  ("c" "Super+c" clear-project)
  ("i" "Super+i" inspect-project)
  ("s" "Super+s" setup-project-context))

;; Binds nothing: the next key leaves it, and does nothing else. noctalia's
;; orrery/keys plugin shows the root keymap's help while it is up.
(defkeymap (root-keys-mode
            :documentation "The keys outside any mode; the next key closes this."))

(defkeymap *root-keymap*
  "Focus"
  ("Super+Left" focus-left)
  ("Super+Right" focus-right)
  ("Super+Up" focus-up)
  ("Super+Down" focus-down)
  ("Super+Alt+Left" reach-left)
  ("Super+Alt+Right" reach-right)
  ("Super+Alt+Up" reach-up)
  ("Super+Alt+Down" reach-down)
  ("Super+Home" focus-previous)
  ("Super+End" focus-next)
  ("Super+period" focus-next-sibling)
  ("Super+comma" focus-previous-sibling)
  ("Super+i" select-parent)
  ("Super+Shift+i" select-child)
  ("Super+Tab" switch-window)

  "Move"
  ("Super+Shift+Left" move-left)
  ("Super+Shift+Right" move-right)
  ("Super+Shift+Up" move-up)
  ("Super+Shift+Down" move-down)
  ("Super+Shift+Alt+Left" "Super+Ctrl+Left" join-left)
  ("Super+Shift+Alt+Right" "Super+Ctrl+Right" join-right)
  ("Super+Shift+Alt+Up" "Super+Ctrl+Up" join-up)
  ("Super+Shift+Alt+Down" "Super+Ctrl+Down" join-down)
  ("Super+Shift+Home" swap-previous)
  ("Super+Shift+End" swap-next)
  ("Super+Shift+Tab" swap-last)

  "Modes"
  ("Super+s" split-mode)
  ("Super+g" group-mode)
  ("Super+slash" start-span)
  ("Super+r" resize-mode)
  ("Super+p" shape-mode)
  ("Super+o" layout-rule-mode)
  ("Super+a" project-mode)
  ("Super+Shift+comma" shell-mode)
  ("Super+Shift+slash" root-keys-mode)
  ("Super+Shift+Escape" *passthrough-keymap*)

  "Layout"
  ("Super+z" promote)
  ("Super+Shift+z" demote)
  ("Super+w" cycle-rule)
  ("Super+Shift+w" cycle-root-rule)
  ("Super+t" toggle-share)
  ("Super+Shift+s" strip)
  ("Super+Shift+r" cycle-column-width)
  ("Super+Shift+g" toggle-gaps)
  ("Super+Ctrl+b" toggle-title-bars)

  "Window"
  ("Super+q" close-window)
  ("Super+f" toggle-fullscreen)
  ("Super+m" toggle-maximized)
  ("Super+Shift+m" minimise)
  ("Super+Alt+n" (minimise-tier :others))
  ("Super+Alt+Shift+n" (minimise-tier :all))
  ("Super+Alt+m" restore-last)
  ("Super+Alt+Shift+m" detach-minimised)
  ("Super+d" detach-window)
  ("Super+c" copy-windows)
  ("Super+Shift+c" cut-windows)
  ("Super+v" paste-windows)
  ("Super+Alt+v" pick-embed-panel)

  "Layer"
  ("Super+l" toggle-floating)
  ("Super+Shift+l" focus-other-layer)
  ("Super+Alt+l" focus-other-layer) ; easier because home row mods
  ("Super+Ctrl+l" pin)
  ("Super+F1" (toggle-show-tier :floats))
  ("Super+F2" (toggle-show-tier :pinned))
  ("Super+F3" (toggle-show-tier :pad))

  "Context"
  ("Super+Next" next-context)
  ("Super+Prior" previous-context)
  ("Super+Shift+Next" carry-to-next-context)
  ("Super+Shift+Prior" carry-to-previous-context)
  ("Super+Ctrl+Shift+Next" move-to-next-context)
  ("Super+Ctrl+Shift+Prior" move-to-previous-context)
  ("Super+Ctrl+Next" swap-context-next)
  ("Super+Ctrl+Prior" swap-context-previous)
  ("Super+Alt+Next" attach-to-next-context)
  ("Super+Alt+Prior" attach-to-previous-context)
  ("Super+grave" last-context)
  ("Super+Ctrl+r" prompt-rename-context)
  ("Super+Ctrl+o" attach-orphans)
  ("Super+Ctrl+Shift+q" close-context)
  ("Super+1" (switch-context 1))
  ("Super+2" (switch-context 2))
  ("Super+3" (switch-context 3))
  ("Super+4" (switch-context 4))
  ("Super+5" (switch-context 5))
  ("Super+6" (switch-context 6))
  ("Super+7" (switch-context 7))
  ("Super+8" (switch-context 8))
  ("Super+9" (switch-context 9))
  ("Super+Shift+1" (move-to-context 1))
  ("Super+Shift+2" (move-to-context 2))
  ("Super+Shift+3" (move-to-context 3))
  ("Super+Shift+4" (move-to-context 4))
  ("Super+Shift+5" (move-to-context 5))
  ("Super+Shift+6" (move-to-context 6))
  ("Super+Shift+7" (move-to-context 7))
  ("Super+Shift+8" (move-to-context 8))
  ("Super+Shift+9" (move-to-context 9))

  "Output"
  ("Super+u" (focus-output :next))
  ("Super+Shift+u" (carry-to-output :next))
  ("Super+Ctrl+Shift+u" (move-to-output :next))
  ("Super+Ctrl+u" toggle-hold)

  "Pointer"
  ("Super+MouseLeft" drag-under-pointer)
  ("Super+Shift+MouseLeft" drag-under-pointer)
  ("Super+Alt+MouseLeft" drag-under-pointer)
  ("Super+MouseRight" drag-resize)

  "Wheel"
  ;; Or a touchpad's scroll. Shift turns an up-and-down wheel sideways,
  ;; as applications do.
  ("Super+WheelUp" previous-context)
  ("Super+WheelDown" next-context)
  ("Super+Ctrl+WheelUp" carry-to-previous-context)
  ("Super+Ctrl+WheelDown" carry-to-next-context)
  ("Super+WheelLeft" "Super+Shift+WheelUp" focus-left)
  ("Super+WheelRight" "Super+Shift+WheelDown" focus-right)
  ("Super+Ctrl+WheelLeft" "Super+Ctrl+Shift+WheelUp" move-left)
  ("Super+Ctrl+WheelRight" "Super+Ctrl+Shift+WheelDown" move-right)

  "Shell"
  ("Super+Return" spawn-terminal)
  ("Super+x" pick-command)
  ("Super+j" pick-context-panel)
  ("Super+Shift+j" pick-send-panel)
  ("Super+Shift+t" pick-tree-panel)
  ("Super+Alt+space" toggle-launcher)
  ("Super+b" toggle-bar)
  ("Print" screenshot-area)
  ("Ctrl+Print" screenshot)

  "Media"
  ("XF86AudioRaiseVolume" raise-volume :locked t)
  ("XF86AudioLowerVolume" lower-volume :locked t)
  ("XF86AudioMute" toggle-mute :locked t)
  ("XF86AudioMicMute" toggle-mic-mute :locked t)
  ("XF86AudioPlay" toggle-playback :locked t)
  ("XF86AudioPause" toggle-playback :locked t)
  ("XF86AudioPrev" previous-track :locked t)
  ("XF86AudioNext" next-track :locked t)
  ("XF86MonBrightnessUp" raise-brightness :locked t)
  ("XF86MonBrightnessDown" lower-brightness :locked t)

  "Session"
  ("Ctrl+Alt+Delete" open-session-panel)
  ("Super+Ctrl+Shift+F12" quit)
  ("Super+Ctrl+Shift+l" lock-session)
  ("Super+Ctrl+p" toggle-display-power))
