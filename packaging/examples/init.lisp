;;;; An init file for orrery, to copy to ~/.config/orrery/init.lisp and edit.
;;;; orrery loads it each time it starts.
;;;;
;;;; As it stands it changes nothing: orrery's own keys and settings apply. The
;;;; examples are commented out with one semicolon and a space. To use one, delete
;;;; the leading "; " from each of its lines, then press Super+Ctrl+Shift+F12: orrery
;;;; starts again with the new settings, and your windows stay.
;;;;
;;;; An error in this file skips the rest of it, and is written to the log,
;;;; ~/.local/state/orrery/session.log. orrery's own keys still work.

;;; Terminal

;; Super+Return opens foot. To open Ghostty instead, install it first, then use:

; (setf orrery:*terminal* 'orrery:ghostty-terminal)

;;; Keys

;; Give a key another command. What it did before is replaced; Super+F here
;; toggled fullscreen:

; (orrery:bind "Super+f" 'orrery:toggle-maximized)

;; Take a key away:

; (orrery:unbind "Super+Shift+g")

;; Run a program of your own. The first form names a command, from its shell line:

; (orrery:define-shell-commands
;   (start-firefox "firefox" "Start Firefox."))
; (orrery:bind "Super+Shift+Return" 'start-firefox)

;;; Style

;; The space between windows, in pixels:

; (orrery:set-style :inner-gap 12)

;;; Programs that orrery's keys need

;; foot is installed with orrery. The others are optional: press a key whose
;; program is missing, and orrery names it on screen. (Not for Super+Shift+slash: without
;; its plugin nothing shows, and the next key is lost.)
;;
;;   Super+Return                    foot, or the terminal chosen above
;;   Super+Ctrl+Shift+l              noctalia, or swaylock: locks the screen
;;   Super+Alt+space                 noctalia: the launcher
;;   Super+b                         noctalia: the bar
;;   Ctrl+Alt+Delete                 noctalia: the session panel
;;   volume, media, brightness keys  noctalia
;;   Super+Shift+comma, then a key   noctalia: its panels
;;   Super+x                         noctalia and jq: a list of orrery's commands
;;   Super+j                         noctalia, with orrery's picker plugin: go to a context
;;   Super+Shift+j                     the same: send the selection to a context
;;   Super+Shift+t                     the same: choose a window from the tree
;;   Super+Alt+v                       the same: show a context inside this one
;;   Super+v, with nothing copied      the same: attach a window to this context
;;   Super+Ctrl+r                    noctalia: rename the context
;;   Super+p, then o                 noctalia: attach a window that is in no context
;;   Super+Shift+slash               noctalia, with orrery's keys plugin: key help
;;   Print                           grim and slurp: capture a region
;;   Ctrl+Print                      grim: capture every screen
;;   Super+Ctrl+p                    wlopm: turn the screens off or on
;;   Super+a, then e                 $EDITOR or vi, in the terminal
;;   Super+a, then f                 noctalia, the picker plugin, fd and jq:
;;                                     find a file of a project; wl-copy, from
;;                                     wl-clipboard, to copy its path
;;   Super+a, then s, p or a         noctalia, with the picker plugin: projects
;;   Super+a, then Shift+f           xdg-open, from xdg-utils: the file manager
