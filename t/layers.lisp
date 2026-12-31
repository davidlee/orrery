;;;; Tests for the layer check: upward package references, upward qualified
;;;; names in source text, the real tree, and the facade's exported API.

(in-package #:orrery/tests)

(def-suite* layers :in :unit)

;;; Fixture packages. A fixture is named "<PREFIX>.<SHORT>", with a prefix
;;; fresh per test so that a second run in the same image cannot collide.
;;; A spec's LAYER NIL keeps the package out of the layer table, so a test can
;;; show that unlisted packages are ignored; USE and IMPORT entries name either
;;; fixtures (by short name) or real packages (as strings).

(defvar *fixture-counter* 0)

(defvar *fixture-prefix* "ORRERY-FIXTURE")

(defun fresh-fixture-prefix ()
  (format nil "ORRERY-FIXTURE-~D" (incf *fixture-counter*)))

(defun fixture-name (short)
  "The full package name of the fixture named SHORT."
  (format nil "~A.~A" *fixture-prefix* short))

(defun fixture-package (short)
  "The fixture package named SHORT, or a real package when SHORT is a string."
  (let ((name (if (stringp short) short (fixture-name short))))
    (or (find-package name)
        (error "No package ~A; is it missing from the fixture list?" name))))

(defun use-designator (short)
  "The :use designator for a fixture USE entry."
  (if (stringp short) short (fixture-name short)))

(defun make-fixtures (specs)
  "Create the packages in SPECS, in order, and return what was created.
Each spec is (SHORT LAYER &KEY USE IMPORT); an IMPORT entry is (FROM . SYMBOL)."
  (let ((created '()))
    (handler-case
        (progn
          (dolist (spec specs)
            (destructuring-bind (short layer &key use import) spec
              (declare (ignore layer))
              (let ((package (make-package (fixture-name short)
                                           :use (mapcar #'use-designator
                                                        (cons "CL" use)))))
                (push package created)
                (dolist (entry import)
                  (import (intern (cdr entry) (fixture-package (car entry)))
                          package)))))
          (nreverse created))
      (error (condition)
        (dolist (package created)
          (delete-package package))
        (error condition)))))

(defun fixture-layers (specs)
  "The layer table for SPECS: (NAME . LAYER), skipping specs with no layer."
  (loop for (short layer) in specs
        when layer
          collect (cons (fixture-name short) layer)))

(defmacro with-fixtures (layers (&rest specs) &body body)
  "Create the fixture packages in SPECS, bind LAYERS to their layer table, run
BODY, then delete the packages. See make-fixtures for the spec syntax."
  (let ((packages (gensym "PACKAGES")))
    `(let* ((*fixture-prefix* (fresh-fixture-prefix))
            (,packages '())
            (,layers (fixture-layers ',specs)))
       (unwind-protect
            (progn
              (setf ,packages (make-fixtures ',specs))
              ,@body)
         ;; Newest first: a package cannot be deleted while another uses it.
         (dolist (package (reverse ,packages))
           (delete-package package))))))

(defun same-name-p (left right)
  "True when LEFT and RIGHT are both strings naming the same package."
  (and (stringp left) (stringp right) (string-equal left right)))

;;; The package side of the check.

(test upward-use-is-a-violation
  "A package that :uses a higher-layer package is one violation: (USER . USED)."
  (with-fixtures layers ((high 1)
                         (low 0 :use (high)))
    (let ((violations (orrery/layers:package-violations layers)))
      (is (= 1 (length violations))
          "expected exactly one violation, got ~S" violations)
      (is (same-name-p (caar violations) (fixture-name 'low))
          "the offender should be the package doing the using, got ~S"
          (car violations))
      (is (same-name-p (cdar violations) (fixture-name 'high))
          "the source should be the package used, got ~S" (car violations)))))

(test upward-import-is-a-violation
  "Importing a symbol from a higher-layer package is a violation too, even
when the importing package does not :use the source."
  (with-fixtures layers ((high 1)
                         (low 0 :import ((high . "INNER"))))
    (let ((violations (orrery/layers:package-violations layers)))
      (is (= 1 (length violations))
          "expected exactly one violation, got ~S" violations)
      (is (same-name-p (caar violations) (fixture-name 'low))
          "the offender should be the package doing the importing, got ~S"
          (car violations))
      (is (same-name-p (cdar violations) (fixture-name 'high))
          "the source should be the package imported from, got ~S"
          (car violations)))))

(test downward-and-unknown-ignored
  "Uses and imports that point down a layer, or at packages outside the table,
are not violations."
  (with-fixtures layers ((base 0)
                         (stranger nil)
                         (mid 1 :use (base stranger "CL")
                              :import ((base . "INNER")
                                       (stranger . "OUTSIDE"))))
    (let ((violations (orrery/layers:package-violations layers)))
      (is (null violations)
          "downward and out-of-table references are not violations, got ~S"
          violations))))

;;; The text side of the check, over the real layer table.

(defun source-violations (file-layer text)
  (orrery/layers:source-violations orrery/layers:*layers* file-layer text))

(test qualified-upward-reference-found
  "An orrery.<name>: or orrery.<name>:: reference to a higher layer is a
violation, reported as written; same-layer, lower-layer and non-boundary
tokens are not."
  (is (equal '("orrery.session:call-in-wm" "orrery.wm::manage"
               "ORRERY.COMMANDS:run-command" "orrery:start")
             (source-violations
              1
              (format nil "(orrery.session:call-in-wm w) (orrery.wm::manage wm) ~
                           ORRERY.COMMANDS:run-command orrery:start")))
      "single and double colon, an uppercase token and the bare facade token")
  (is (null (source-violations
             1
             (format nil "(orrery.model:rect 0 0 1 1) (orrery.foreign:nothing) ~
                          (orrery/tests:helper) (my-orrery.wm:steal) (cl:mapc)")))
      "same layer, lower layer, a slash package and a non-boundary token")
  (is (null (source-violations 4 "orrery.session:start orrery.river:dispatch"))
      "same layer and lower layer from the session layer")
  (is (null (source-violations 6 "orrery.session:start"))
      "nothing is above the facade"))

;;; The tree walk, over a planted tree and over the real one.

(defun call-with-planted-tree (files function)
  "Write FILES, a list of (RELATIVE-PATH . TEXT), under a fresh temporary
directory, call FUNCTION with that directory, then delete it."
  (let ((root (fresh-temporary-directory "orrery-layers")))
    (unwind-protect
         (progn
           (loop for (path . text) in files
                 for file = (uiop:merge-pathnames* path root)
                 do (ensure-directories-exist file)
                    (with-open-file (out file :direction :output)
                      (write-string text out)))
           (funcall function root))
      (uiop:delete-directory-tree root :validate t :if-does-not-exist :ignore))))

(test tree-violations-finds-planted-reference
  "A file under src/<layer>/ naming a higher layer is reported; a lower-layer
reference in a higher layer's file, and files directly under src/, are not."
  (call-with-planted-tree
   '(("model/bad.lisp" . "(orrery.session:call-in-wm (lambda ()))")
     ("session/fine.lisp" . "(orrery.model:rect 0 0 1 1)")
     ("packages.lisp" . "(orrery.commands::anything)"))
   (lambda (root)
     (let ((violations (orrery/layers:tree-violations
                        orrery/layers:*layers* root)))
       (is (= 1 (length violations))
           "expected only the planted model/ reference, got ~S" violations)
       (is (search "orrery.session:call-in-wm" (first violations))
           "the report should name the reference, got ~S" violations)
       (is (search "bad.lisp" (first violations))
           "the report should name the file, got ~S" violations)))))

;;; The real tree and the facade's API.

(test orrery-tree-is-clean
  "orrery's own source has no upward layer reference."
  (let ((violations (orrery/layers:tree-violations
                     orrery/layers:*layers*
                     (asdf:system-relative-pathname "orrery" "src/"))))
    (is (null violations)
        "src/ should have no upward layer references, got ~S" violations)))

(defparameter *facade-exports*
  '(start stop refresh call-in-wm spawn *wm* main not-running no-answer still-running
    start-control-socket stop-control-socket rule-params rule-params-key
    container-with-param tree-clear-param rule-defaults rule-default
    recent-errors skipped-error-condition
    skipped-error-backtrace skipped-error-time skipped-error-report
    skipped-error-kind defcommand defquery refuse bind
    bind-keys unbind defkeymap *root-keymap* parse-key invalid-key enter-keymap
    leave-keymap *cancel-keys* entered-keymap current-context find-context
    pinned-context checked-merge-attributes trailing-context sequence-context-p
    context-new-window-policy ensure-pad summon-pad pad-shown-p
    tier-shown-p reveal-float
    shown-pad add-window-claim window-claim-pending-p remove-window-claim
    windows-with-attribute
    share-h run-h share-v master-stack grid overlay
    tabbed accordion placement rect rect-x rect-y rect-width rect-height
    split-weighted rule-traits make-rule-traits rule-traits-with rule-traits-axis
    rule-traits-transparent-p rule-traits-move-edge rule-traits-step
    rule-traits-beside rule-traits-entry rule-traits-cross-rule rule-traits-mirror
    rule-traits-reserve rule-traits-style-params rule-traits-root-only-p
    rule-traits-child-insets rule-axis axis-step entry-predecessor
    default-move-edge default-step default-beside default-entry child-item child-weight container-rule
    container-children container-params placement-rect placement-visible-p
    plan-placement clamp-transfer trade-weight presented-cell showing-cell
    cell-tree cell-plan edit-tree *rules* *default-rule* *new-window-policy*
    *new-window-floats-p* dialog-p window-parent window-of-app-p
    *scroll-threshold*
    *scroll-cooldown* *double-click-interval* container child
    tree-windows tree-set-rule tree-set-param wm-windows wm-area window-width
    window-height window-app-id window-title *style* *cursor-theme* make-style make-ring ring-width
    ring-focused ring-unfocused ring-reserved-p style-inner-gap style-padding
    style-rings style-bar-height style-title-bars
    style-dialog-title-bars style-tab-focused
    style-tab-active style-tab-inactive style-bar-focused style-bar-active
    style-bar-inactive style-bar-minimised style-bar-border style-font-family
    style-font-size style-selection-width style-selection-colour
    style-split-width style-split-colour style-pad-dim
    style-float-offset style-float-margin style-float-shadow style-inner-border
    style-outer-border style-container-border style-embed-border style-nested-gap style-strip-centre
    style-strip-centre-fitting style-with style-title-badge style-layout-icons style-icon-size
    style-pinned style-classified pinned-style *layout-icons* *activation-wait* *linger-margin*
    *idle-timeout*
    defclassifier window-attribute *classifier-budget*
    *project-registry-file* *project-json-export-file* *project-toml-export-file*
    *show-context-name*)
  "The facade's names from below the commands: every one is curated.")

(defun external-symbol-names (package)
  "The names of PACKAGE's external symbols, sorted."
  (let ((names '()))
    (do-external-symbols (symbol package)
      (push (symbol-name symbol) names))
    (sort names #'string<)))

(test facade-exports-public-api
  "The external symbols of ORRERY are the curated names and all that the commands
layer exports."
  (let* ((expected (append (mapcar #'string *facade-exports*)
                           (external-symbol-names "ORRERY.COMMANDS")))
         (actual (external-symbol-names "ORRERY")))
    (is (null (set-difference expected actual :test #'string=))
        "missing from ORRERY's exports: ~S"
        (set-difference expected actual :test #'string=))
    (is (null (set-difference actual expected :test #'string=))
        "unexpected ORRERY exports: ~S"
        (set-difference actual expected :test #'string=))))

;;; SL-048: the context attribute record is reachable from the facade, its slot
;;; accessor is not.

(defun external-in-orrery-p (name)
  "True when the symbol called NAME is an external symbol of ORRERY."
  (eq :external (nth-value 1 (find-symbol (string-upcase name) "ORRERY"))))

(test context-attribute-facade-exports
  "The facade exports the context attribute operations and not the raw slot."
  (dolist (name '("checked-merge-attributes" "context-attributes"
                  "set-context-attributes" "trailing-context"
                  "sequence-context-p" "contexts"))
    (is (external-in-orrery-p name) "ORRERY does not export ~A" name))
  (is (not (external-in-orrery-p "context-extension-record"))
      "ORRERY exports the raw record accessor")
  (is (not (external-in-orrery-p "check-wm-thread"))
      "ORRERY exports the thread guard"))

;;; SL-053: what a config needs to write the promoted project workflow.

(test project-workflow-facade-exports
  "The facade exports the project workflow's names, but neither the library's
structure name nor the request the picker commands are built on."
  (dolist (name '("project-mode" "current-project-id" "current-project"
                  "current-project-root" "current-working-directory"
                  "*file-actions*" "default-file-actions" "*project-file-source*"
                  "*project-registry-file*" "*project-json-export-file*"
                  "*project-toml-export-file*" "*file-manager*" "*editor*"
                  "*terminal*" "foot-terminal" "ghostty-terminal" "kitty-terminal"
                  "open-terminal"))
    (is (external-in-orrery-p name) "ORRERY does not export ~A" name))
  (dolist (name '("project" "open-picker"))
    (is (not (external-in-orrery-p name)) "ORRERY exports ~A" name)))

;;; DEC-293: every slot SET-STYLE can set has a reader in the facade.

(test every-settable-style-slot-has-a-facade-reader
  "Each style slot is settable by its keyword, and ORRERY exports its reader."
  (let ((style (orrery:make-style)))
    (dolist (slot (sb-mop:class-slots (class-of style)))
      (let* ((name (symbol-name (sb-mop:slot-definition-name slot)))
             (reader (find-symbol (concatenate 'string "STYLE-" name) "ORRERY")))
        (finishes (orrery.model:style-with style (intern name "KEYWORD")
                                     (slot-value style
                                                 (sb-mop:slot-definition-name slot))))
        (is (and reader
                 (eq :external (nth-value 1 (find-symbol (symbol-name reader)
                                                         "ORRERY")))
                 (fboundp reader))
            "no ORRERY reader for the style slot ~A" name)))))

(test every-command-is-in-the-facade
  "A command on the socket has its name in ORRERY, so a config can bind it."
  (loop for entry in (orrery.session::table-entry-list
                      orrery.session::*command-table*)
        for name = (orrery.session::entry-name entry)
        when (and (eq :command (orrery.session::entry-kind entry))
                  (eq (find-package "ORRERY.COMMANDS") (symbol-package name)))
          do (is (eq :external (nth-value 1 (find-symbol (symbol-name name)
                                                         "ORRERY")))
                 "~S is not exported from ORRERY" name)))

(test the-minimise-commands-are-in-the-facade
  (dolist (name '(minimise restore-last detach-minimised))
    (is (eq :external (nth-value 1 (find-symbol (symbol-name name) "ORRERY"))) "~A" name)))
