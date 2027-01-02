;;;; Restore fixtures: a saved file named by its windows, a WM that waits to
;;;; apply one, and what a restore rebuilds read back. Windows are the ones
;;;; river announced (not yet adopted, with an identifier), a saved state is
;;;; made from literals, and every reader reads WM state, recorded requests,
;;;; published snapshots or the report on stderr.

(in-package #:orrery/tests)

(defun identifier-named (name)
  "The identifier river gave the window called NAME, a string."
  (format nil "river-~A" name))

(defun give-identifiers (&rest windows-and-names)
  "Give each window of WINDOWS-AND-NAMES, alternately windows and names, the
identifier river gives the window of that name."
  (loop for (window name) on windows-and-names by #'cddr
        do (setf (window-identifier window) (identifier-named name))))

(defun saved-id-named (name)
  "The orrery id a saved state holds for the window called NAME: a valid minted
id, unlike the one the window was announced with."
  (format nil "~A22" name))

(defun window-literal-named (name &rest overrides)
  "The window literal of the window called NAME (see WINDOW-LITERAL), OVERRIDES
applied."
  (apply #'window-literal :identifier (identifier-named name)
                          :id (saved-id-named name)
                          overrides))

(defun children-named (&rest items)
  "Saved tree children, one per item: a window's name or a saved container, or
either in a list with SAVED-CHILD-LITERAL's options, (ITEM :WIDTH 1/3)."
  (flet ((bare-p (item)
           (or (stringp item) (eq (first item) :container))))
    (loop for item in items
          for (held . options) = (if (bare-p item) (list item) item)
          collect (apply #'saved-child-literal
                         (if (stringp held) (identifier-named held) held)
                         options))))

(defun entries-named (&rest names)
  "Saved floating entries, one per window name (see FLOATING-LITERAL)."
  (mapcar (lambda (name) (floating-literal (identifier-named name))) names))

(defun container-literal (id items &key (rule '("ORRERY.MODEL" "SHARE-H")) params)
  "A saved container ID of RULE, a saved rule, holding ITEMS (see
CHILDREN-NAMED)."
  (saved-tree-literal :id id :rule rule :params params
                      :children (apply #'children-named items)))

(defun focus-literal (&rest pairs)
  "A saved focus: each of PAIRS, (context-id . window name), as the file holds
it, (context-id . identifier)."
  (loop for (context-id . name) in pairs
        collect (cons context-id (identifier-named name))))

(defun saved-state-named (contexts names &key focus pad)
  "A saved state of the context literals CONTEXTS, the windows NAMES, each a name
or (name . WINDOW-LITERAL-NAMED's overrides), FOCUS, a list of pairs as for
FOCUS-LITERAL, and PAD, a PAD-LITERAL or NIL."
  (saved-state-of :contexts contexts
                  :windows (mapcar (lambda (name)
                                     (apply #'window-literal-named
                                            (alexandria:ensure-list name)))
                                   names)
                  :focus (apply #'focus-literal focus)
                  :pad pad))

(defun one-context-state (&rest names)
  "A saved state of one context, cxa, whose tree holds the windows NAMES in a
share-h and whose focus is the first of them."
  (saved-state-named
   (list (context-literal :id "cxa" :ordinal 1
                          :tree (container-literal "ka2" names)))
   names :focus (mapcar (lambda (name) (cons "cxa" name)) names)))

(defun restoring-wm (saved names &key (minter (alphabet-minter)) subscribers
                                   on-restore-failed held-p (seats (list (make-seat :seat)))
                                   (identified-p t) (identify #'identifier-named))
  "A WM that waits to apply SAVED, held when HELD-P, with the windows NAMES announced by river, not
yet adopted, each with its identifier (none when IDENTIFIED-P is NIL, a river
below protocol 4), which IDENTIFY makes of its name, and an id from MINTER: (values WM
WINDOWS CALLS), CALLS as for PUBLISH-RECORDER, whose subscriber follows SUBSCRIBERS. The
ids of the WM's own contexts come from MINTER first."
  (multiple-value-bind (recorder calls) (publish-recorder)
    (let* ((wm (make-test-wm :minter minter :seats seats :pending-restore saved
                             :subscribers (append subscribers (list recorder))
                             :on-restore-failed on-restore-failed :held-p held-p))
           (windows (mapcar (lambda (name)
                              (identified-window (funcall minter) :adopted-p nil
                                                 :identifier (and identified-p
                                                                  (funcall identify name))))
                            names)))
      (apply #'register-windows wm windows)
      (values wm windows calls))))

(defmacro with-restore ((wm windows calls &rest restoring-keys) saved &body body)
  "Run BODY under the configuration a manage sequence reads, with WM, the WM
RESTORING-WM makes for SAVED and RESTORING-KEYS, its windows bound to the
symbols of WINDOWS, which name them (a symbol A names the window \"a\", whose
identifier is the one SNAPSHOT-WINDOW gives \"a\"), and CALLS as RESTORING-WM
returns it."
  (let ((all (gensym "WINDOWS")))
    `(with-manage-config
       (multiple-value-bind (,wm ,all ,calls)
           (restoring-wm ,saved ',(mapcar (lambda (symbol) (string-downcase (symbol-name symbol)))
                                          windows)
                         ,@restoring-keys)
         (declare (ignorable ,wm ,calls))
         (destructuring-bind ,windows ,all
           (declare (ignorable ,@windows))
           ,@body)))))

(defun settled (wm &key signals)
  "One SETTLE-RESTORE of WM with river's requests recorded (SIGNALS as for
REQUESTS-SENT): (values REQUESTS REPORT), REPORT what it wrote on stderr."
  (let* ((error-output (make-string-output-stream))
         (sent (let ((*error-output* error-output))
                 (requests-sent *manage-requests* (lambda () (settle-restore wm))
                                :signals signals))))
    (values sent (get-output-stream-string error-output))))

(defun report-lines (report)
  "The lines of REPORT, a string, that are not empty."
  (with-input-from-string (stream report)
    (loop for line = (read-line stream nil)
          while line
          unless (string= "" line)
            collect line)))

(defun restart-lines (report)
  "The lines of REPORT without the prefix every line of a restore's report
carries."
  (let ((prefix "orrery: restart state: ")
        (lines (report-lines report)))
    (is (every (lambda (line) (eql 0 (search prefix line))) lines)
        "a line lacks the restart-state prefix: ~S" report)
    (mapcar (lambda (line) (subseq line (min (length prefix) (length line)))) lines)))

(defun restored-contexts (wm)
  "What a restore rebuilds of each context of WM, in its most recently used
order: (id ordinal name policy visited-p)."
  (mapcar (lambda (context)
            (list (context-id context) (orrery.wm::context-ordinal context)
                  (context-name context) (context-new-window-policy context)
                  (orrery.wm::context-visited-p context)))
          (orrery.wm::wm-contexts wm)))

(defun named-by-identifier (windows form)
  "FORM with each of WINDOWS written as its river identifier."
  (sublis (mapcar (lambda (window) (cons window (window-identifier window))) windows)
          form))

(defun cell-forms (wm windows)
  "The cell of each context of WM's sequence, in its most recently used order, as
data: (tree floating), the tree as DETAILED-TREE-FORM gives it, the floating list
as FLOATING-LIST-FORM, each of WINDOWS written as its river identifier. An
overlay, the pin or a pad, is outside the sequence and not one."
  (mapcar (lambda (cell)
            (named-by-identifier windows
                                 (list (detailed-tree-form (cell-tree cell))
                                       (floating-list-form (cell-floating cell)))))
          (mapcar (lambda (context) (cell-of wm context))
                  (orrery.wm::wm-contexts wm))))

(defun focus-pairs (wm)
  "The primary seat's stored history as (context-id . identifier), most recent
first."
  (mapcar (lambda (occurrence)
            (cons (context-id (cell-context wm (occurrence-cell occurrence)))
                  (window-identifier (occurrence-window occurrence))))
          (seat-stored-history (first (wm-seats wm)))))

(defun keyboard-place (seat wm)
  "Where SEAT's keyboard is in WM, as a restart can preserve it: the focused
window's river identifier, or NIL, and the id of the context it is in."
  (multiple-value-bind (window cell) (keyboard-focus seat wm)
    (list (and window (window-identifier window))
          (context-id (cell-context wm cell)))))

;;; A WM restored and settled, for a file named by its windows

(defun restored-wm (saved names &rest restoring-keys)
  "A WM restored from SAVED, its windows the names NAMES (see RESTORING-WM, which is given
RESTORING-KEYS),
settled under the configuration a manage sequence reads: (values WM WINDOWS
REPORT), WINDOWS in NAMES' order, REPORT what the restore wrote on stderr. The
configuration is not kept: a caller whose later commands need it binds it again
with WITH-MANAGE-CONFIG."
  (with-manage-config
    (multiple-value-bind (wm windows)
        (apply #'restoring-wm saved names restoring-keys)
      (values wm windows (nth-value 1 (settled wm))))))

(defun restarted (wm &rest unsaved)
  "A WM restored from the file WM's snapshot makes, its windows those the file
holds and those named UNSAVED, which river announces though the file has no
facts for them: (values NEW WINDOWS), WINDOWS in that order."
  (let ((saved (round-trip (state-snapshot wm)))
        (prefix (length (identifier-named ""))))
    (restored-wm saved
                 (append (mapcar (lambda (facts)
                                   (subseq (window-facts-identifier facts) prefix))
                                 (saved-state-windows saved))
                         unsaved))))

;;; A file whose pinned context holds a tile

(defun restored-pinned-tile-wm ()
  "A WM restored from a file whose sequence has one context, cxa,
tiling A, and whose pinned context, cxp, trees TILE and nothing else: (values
WM (list A TILE) REPORT), REPORT what the restore wrote on stderr. TILE stays
in the pinned cell's tree, undrawn: move-window is how it comes back."
  (restored-wm
   (saved-state-named
    (list (context-literal :id "cxa" :ordinal 1
                           :tree (container-literal "ka2" '("a")))
          (context-literal :id "cxp" :role :pinned :ordinal 0
                           :tree (container-literal "kb2" '("tile"))))
    '("a" "tile"))
   '("a" "tile")))

(defun identified-pad-wm (base pad &key (seats (list (make-seat :seat))))
  "A WM whose windows river has identified, so that a snapshot keeps them, and
whose ids are valid minted ones. BASE and PAD are lists of window names: BASE
tiles in the current context, its first window focused, and PAD floats in the
pad \"term\", which is not summoned. (values WM PAD SEAT NAMED), NAMED a function
from a name to its window."
  (let* ((mint (alphabet-minter))
         (windows (mapcar (lambda (name) (cons name (snapshot-window mint name)))
                          (append base pad)))
         (named (lambda (name) (cdr (assoc name windows :test #'equal))))
         (tiles (mapcar named base))
         (wm (make-pad-wm :minter mint :seats seats :area '(0 0 100 100)
                          :tree (list* 'share-h nil tiles)
                          :focus (and seats (list (first tiles)))
                          :pinned '() :pad "term"
                          :pads (apply #'floats-in-box (mapcar named pad)))))
    (values wm (find-context wm "term") (wm-seat wm) named)))

(defun close-and-reap (wm window)
  "Close WINDOW as river reports it, and reap it from WM."
  (setf (window-closed-p window) t)
  (reap-sent wm))

;;; A file that names its monitors, restored, and one display

(defun saved-of (snapshot)
  "The saved state the file that names SNAPSHOT's monitors decodes to."
  (decoded-state (monitors-body snapshot)))

(defun restored-as-saved (saved)
  "RESTORED-WM of SAVED, a decoded file, its windows those the file holds, under their own
identifiers and in file order, and its minter seeded as a start seeds it."
  (restored-wm saved (mapcar #'window-facts-identifier (saved-state-windows saved))
               :identify #'identity
               :minter (restored-minter saved :generate (alphabet-minter))))

(defun give-display (wm &optional (width 1000) (height 500))
  "Give WM a sized display that no monitor has taken, as river's one is before a monitor is
matched to it; return its output."
  (let ((output (proxied-output width height)))
    (alexandria:appendf (wm-outputs wm) (list output))
    output))

(defun saved-text (wm)
  "The restart file WM's state makes."
  (encode-snapshot (state-snapshot wm)))

;;; The checked-in files of older formats, and what the WM restored from one has

(defun old-file (name pad-floats-p)
  "The text of the checked-in restart file NAME; with PAD-FLOATS-P, its pad floating p where
the file trees it."
  (let* ((text (restart-file-fixture name))
         (tiled "((1 COMMON-LISP:NIL COMMON-LISP:NIL \"p\"))")
         (none ":FLOATING COMMON-LISP:NIL")
         (at (search tiled text))
         (floating (and at (search none text :start2 at))))
    (assert floating () "~A trees no p" name)
    (if pad-floats-p
        (format nil "~A()~A:FLOATING ((1 COMMON-LISP:NIL (1/4 1/4 1/2 1/2) \"p\"))~A"
                (subseq text 0 at)
                (subseq text (+ at (length tiled)) floating)
                (subseq text (+ floating (length none))))
        text)))

(defun check-pad-and-focus (wm pad-floats-p description)
  "Check the shown pad, the keyboard and the focus order the old files hold."
  (is (eq (find-context wm "term") (shown-pad wm)) "~A: the pad is not shown" description)
  (is (equal (if pad-floats-p '("p" "k3m9q2x") '("a" "ctxa"))
             (keyboard-place (wm-seat wm) wm))
      "~A: the keyboard" description)
  (is (equal '(("k3m9q2x" . "p") ("ctxa" . "a")) (focus-pairs wm))
      "~A: the focus order" description))

(defun check-pad-window (wm window pad-floats-p description)
  (let ((cell (cell-of wm "term")))
    (is (equal (list window)
               (if pad-floats-p
                   (mapcar #'child-item (cell-floating cell))
                   (tree-windows (cell-tree cell))))
        "~A: the pad's window" description)))

(defun check-format-14 (wm windows pad-floats-p description)
  "Check WM, restored from the format 14 file or from what it saved, its WINDOWS a f b p."
  (destructuring-bind (a f b p) windows
    (check-pad-and-focus wm pad-floats-p description)
    (check-pad-window wm p pad-floats-p description)
    (is (equal '("wa" "wf" "wb" "wp") (mapcar #'window-id windows)) "~A: ids" description)
    (let ((mail (cell-of wm "mail")))
      (is (equal '("222" "223" "224")
                 (list (container-id (cell-tree mail))
                       (container-id (cell-tree (cell-of wm "home")))
                       (container-id (cell-tree (cell-of wm "term")))))
          "~A: container ids" description)
      (is (equal (list a) (tree-windows (cell-tree mail))) "~A: the tile" description)
      (is (equal (list f) (mapcar #'child-item (cell-floating mail)))
          "~A: the float" description)
      (is (equalp (rect 1/4 1/4 1/2 1/2) (child-box (first (cell-floating mail))))
          "~A: its box" description)
      (is (null (set-exclusive-or (list a b f) (held-windows wm mail)))
          "~A: the embed does not show its home" description))))

(defun saved-embed-state (&key (home '("cxh" "home")) (windows '("a" "x" "y"))
                               (embedded "cxh") (marks '(:minimised :on)) focus)
  "A saved state of the context cxa, which tiles a beside an embed of EMBEDDED at weight 2
with MARKS, and of HOME, (id name), which tiles x and y; with WINDOWS and FOCUS, as
SAVED-STATE-NAMED takes them."
  (destructuring-bind (id name) home
    (saved-state-named
     (list (context-literal :id "cxa" :ordinal 1
                            :tree (container-literal
                                   "ka2" (list "a" (list (list :embed embedded) :weight 2
                                                         :marks marks))))
           (context-literal :id id :ordinal 2 :name name
                            :tree (container-literal "kb2" '("x" "y"))))
     windows :focus focus)))
