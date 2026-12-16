# CHR-042: Migrate the live session's restart-state file to format 6 before reloading onto SL-035

SL-035 takes the restart-state format from 5 to 6 and gives each saved context a
required key, `:floats-shown` (SL-035 design § Restart state). A format 5 file
starts fresh on read (DEC-194), so reloading the live session onto that build
would lose its arrangement.

Before the user reloads, rewrite the live file once, as CHR-041 did:

- path: `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state`
- header: `:format 5` to `:format 6`; keep `:session`
- body: add `:floats-shown t` after `:visited` in every context, the pinned one
  and the pads included; a pad with it false is refused
- write after the old orrery stops, since its saver writes a last format 5 file,
  and before the new build reads it

Check the key and its place against the code as built. No migration code goes in
`src` (SPEC-004).

## Outcome (2026-12-16)

Closed as obsolete: the migration was not run. The user restarted straight onto
the new build at 21:05 and rebuilt the layout by hand, and orrery has written the
file as format 6 since. The steps and the script below were tried on a synthetic
file only, never on a live one.

## The steps (2026-12-16, checked against the code as built)

The key and its place are as above: `encode-context` writes `:floats-shown` after
`:visited`, and the decoder wants it, a boolean, in every context. It takes the
keys in any order.

Do this only to restart orrery inside the running river. After a new login the file
is of another river session and is refused whatever its format, so there is nothing
to keep.

In a terminal, in `~/dev/orrery`; the terminal outlives orrery. Put the script at the
end of this file in `/tmp/to-format-6.lisp` (a ready copy:
`.doctrine/state/slice/035/chr-042/to-format-6.lisp`).

1. `just promote`. The running orrery goes on as it is; do not restart it yet. The
   next steps use the promoted checkout, `.worktrees/stable`.
2. Rehearse on a copy, with the old orrery running. This also compiles the new code,
   so the restart is quick:

   ```sh
   export TREE=$PWD/.worktrees/stable
   live=$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state
   cp "$live" /tmp/rehearsal.state
   migrate() { nix develop -c sbcl --noinform --non-interactive --no-userinit --load /tmp/to-format-6.lisp; }
   FILE=/tmp/rehearsal.state migrate
   ```

   It must end with `REWRITTEN: ... contexts, ... windows`. The script has then read
   the new file with the new orrery's own decoder and compared it with the old one.
   On `NOT REWRITTEN`, stop here: nothing live has changed.
3. Find the running orrery: `pgrep -af scripts/session.lisp`, or `(sb-posix:getpid)`
   in its REPL. Then start the real run, which waits for it:

   ```sh
   FILE=$live PID=<the number> migrate
   ```
4. When it says `READY`, call `(orrery:stop)` in the REPL. The old orrery saves a last
   time and exits; the script has loaded already and rewrites that file within a
   fraction of a second. The loop sleeps for a second and the new orrery then has to
   load, so the rewrite should come first. Nothing enforces that: step 5 is the
   check. It prints `REWRITTEN` again.
5. `head -c 60 "$live"` shows `:FORMAT 6`, and the windows are where they were.

**If it says `NOT REWRITTEN`, or the windows come back without their arrangement**: the
last format 5 file is at `$live.format-5`. The script copies it there as soon as it has
read it as format 5, before it checks anything else. If it refused earlier than that,
there is no such file: look at `$live`, then at `$live.bad`, and as a last resort take
`/tmp/rehearsal.state.format-5`, the arrangement as it was at step 2.

- To try again: `cp "$live.format-5" /tmp/again.state`, `FILE=/tmp/again.state migrate`, then
  `PID=<the new orrery>; kill -0 $PID && (while [ -e /proc/$PID ]; do sleep 0.02; done; cp /tmp/again.state "$live") &`,
  and `(orrery:stop)`.
- To go back to the old orrery: `just promote <the old commit>` (`jj log -r stable` before step 1
  names it), then the same line with `$live.format-5` in place of `/tmp/again.state`, and `(orrery:stop)`.

```lisp
;;;; Rewrite orrery's restart-state file from format 5 to 6, once (CHR-042).
;;;;   TREE=... FILE=... PID=... sbcl --noinform --non-interactive --no-userinit --load to-format-6.lisp
;;;; TREE: the checkout of the new orrery, whose own decoder checks the result.
;;;; FILE: the state file; a copy of the old one is kept as FILE.format-5.
;;;; PID, optional: the running orrery; wait until it has exited, so that its last save is
;;;; the one rewritten. Nothing replaces FILE unless the decoder accepts the result.
(require :asdf)

(defparameter *tree* (uiop:ensure-directory-pathname (uiop:getenv "TREE")))
(defparameter *file* (uiop:getenv "FILE"))
(defparameter *pid* (uiop:getenvp "PID"))

(defun give-up (control &rest arguments)
  (format t "~&NOT REWRITTEN: ~?~%" control arguments)
  (finish-output)
  (uiop:quit 1))

;; Quiet: the loading says much, and the last line is the answer.
(handler-case
    (let ((*standard-output* (make-broadcast-stream))
          (*error-output* (make-broadcast-stream)))
      (asdf:initialize-source-registry
       `(:source-registry (:directory ,*tree*) (:tree ,(merge-pathnames "vendor/" *tree*))
                          :inherit-configuration))
      (require :sb-posix)
      (asdf:load-system "orrery")
      (unless (uiop:subpathp (truename (asdf:system-source-directory "orrery")) (truename *tree*))
        (error "it loaded from ~A" (asdf:system-source-directory "orrery"))))
  (error (condition) (give-up "orrery does not load from ~A: ~A" *tree* condition)))

(defun with-flag (context)
  "CONTEXT, a saved context form, with :FLOATS-SHOWN T after :VISITED."
  (loop for (key value) on context by #'cddr
        append (list key value)
        when (eq key :visited) append '(:floats-shown t)))

(defun without-flag (context)
  (loop for (key value) on context by #'cddr
        unless (eq key :floats-shown) append (list key value)))

(defun write-state (path header body)
  "Write the two forms as orrery's encoder does."
  (with-open-file (stream path :direction :output :if-exists :supersede
                               :external-format :utf-8)
    (with-standard-io-syntax
      (let ((*package* (find-package :keyword)) (*print-readably* nil))
        (dolist (form (list header body))
          (prin1 form stream)
          (terpri stream))))))

(defun read-forms (path)
  "The header and the body at PATH, raw."
  (with-open-file (stream path :external-format :utf-8)
    (flet ((form (what)
             (multiple-value-bind (form problem)
                 (orrery.model::read-restart-form stream what)
               (when problem (give-up "~A" problem))
               form)))
      (list (form "header") (form "body")))))

(defun decoded (path)
  "The contexts the new orrery reads at PATH."
  (with-open-file (stream path :external-format :utf-8)
    (multiple-value-bind (format session problem) (orrery.model:read-restart-header stream)
      (declare (ignore session))
      (when problem (give-up "the new header: ~A" problem))
      (unless (eql format orrery.model:+restart-state-format+)
        (give-up "the new orrery reads format ~A, not ~A" orrery.model:+restart-state-format+ format)))
    (multiple-value-bind (state problem) (orrery.model:decode-restart-state stream)
      (when problem (give-up "the new body: ~A" problem))
      (orrery.model:saved-state-contexts state))))

(defun rewrite ()
  (let ((kept (concatenate 'string *file* ".format-5"))
        (new (concatenate 'string *file* ".format-6")))
    (destructuring-bind (header body) (read-forms *file*)
      (unless (eql 5 (getf (rest header) :format))
        (give-up "~A has format ~A, not 5" *file* (getf (rest header) :format)))
      ;; First the copy: a running orrery may write over FILE at any save.
      (uiop:copy-file *file* kept)
      (let ((new-header (copy-list header))
            (new-body (copy-list body)))
        (setf (getf (rest new-header) :format) 6
              (getf new-body :contexts) (mapcar #'with-flag (getf body :contexts)))
        (write-state new new-header new-body)
        (destructuring-bind (header-again body-again) (read-forms new)
          (setf (getf (rest header-again) :format) 5
                (getf body-again :contexts) (mapcar #'without-flag (getf body-again :contexts)))
          (unless (and (equal header header-again) (equal body body-again))
            (give-up "the new file differs in more than the format and the flag: ~A" new))))
      (let ((contexts (decoded new)))
        (sb-posix:chmod new (logand #o777 (sb-posix:stat-mode (sb-posix:stat *file*))))
        (sb-posix:rename new *file*)
        (format t "~&REWRITTEN: ~A, ~D contexts, ~D windows; the old file is ~A~%" *file*
                (length contexts) (length (getf body :windows)) kept)))))

(when *pid*
  (let ((process (format nil "/proc/~A/stat" *pid*)))
    (unless (probe-file process) (give-up "no process ~A" *pid*))
    (format t "~&READY: waiting for process ~A to exit~%" *pid*)
    (finish-output)
    (loop while (probe-file process) do (sleep 0.02))))
(handler-case (rewrite)
  (error (condition) (give-up "~A" condition)))
```
