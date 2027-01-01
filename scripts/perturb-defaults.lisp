;;;; Evidence that no test depends on shipped config (SL-007, design § Test
;;;; independence): change every shipped default to another legal value and run
;;;; both suites once. Not part of any ASDF system, nor of the suite.
;;;;
;;;;   just perturb [NAME]
;;;;
;;;; The recipe sets the justfile's suite-env, which the integration suite
;;;; needs; a bare `sbcl --script scripts/perturb-defaults.lisp [NAME]` must
;;;; set it itself.
;;;;
;;;; One fresh child sbcl makes every perturbation, then runs both suites
;;;; (ISS-027: a child per perturbation, all at once, overloaded the host). A
;;;; failed test names what it read; NAME perturbs that one default only, to
;;;; tell which. The parent never loads orrery; it prints the result, the failed
;;;; test names and the child's log file, and exits non-zero on a failure.
;;;;
;;;; The suites run through run-suite, not asdf:test-system: test-system
;;;; reloads the sources, which would redefine what was perturbed.

(defparameter *root*
  (merge-pathnames "../" (make-pathname :name nil :type nil :defaults *load-truename*))
  "The repository root.")

(defparameter *style-form*
  "(progn (setf (fdefinition 'orrery.wm:default-style)
              (lambda ()
                (orrery.model:make-style
                 :inner-gap 3 :padding (list 7 1 5 2)
                 :rings (list (orrery.model:make-ring :width 5 :focused \"#ff0000\" :unfocused \"#00ff00\")
                              (orrery.model:make-ring :width 3 :focused \"#0000ff\" :unfocused \"#ffffff\"
                                                      :reserved-p nil))
                 :bar-height 31 :title-bars t
                 :tab-focused (list \"#111111\" \"#eeeeee\")
                 :bar-focused (list \"#222222\" \"#dddddd\")
                 :bar-active (list \"#333333\" \"#cccccc\")
                 :bar-inactive (list \"#444444\" \"#bbbbbb\")
                 :bar-minimised (list \"#555555\" \"#aaaaaa\")
                 :selection-width 5 :selection-colour \"#00ffff\"
                 :split-width 9 :split-colour \"#ffff0080\"
                 :pad-dim \"#ff00ff66\"
                 :font-family \"DejaVu Sans\" :font-size 17
                 :float-offset (list 9 -5) :float-margin 11
                 :float-shadow (list (list 2 4) \"#ff000080\")
                 :strip-centre :always :strip-centre-fitting t
                 :layout-icons (list 'orrery.model:share-h \"#\"
                                     'orrery.model:tabbed
                                     (getf orrery.model:*layout-icons* 'orrery.model:tabbed))
                 :icon-size 23
                 :classified (list (list (list \"orrery-perturb\" \"perturbed\")
                                         :rises t
                                         :bar-inactive (list \"#666666\" \"#999999\")
                                         :inner-border (list :focused \"#123123\"))))))
        (orrery.wm:default-style))"
  "A form, evaluated in the child, whose value is a style unlike the shipped
one; it also redefines default-style to answer it.")

(defparameter *emptied-keymap-form*
  "(let ((keymap old))
     (dolist (key (orrery.model:keymap-keys old) keymap)
       (setf keymap (orrery.model:keymap-unbind keymap key))))"
  "A form whose value is OLD, a keymap, with every binding removed and its mode
options kept.")

(defun rule-defaults-form (rule row)
  "A form whose value is OLD, the table of rule defaults, with the entry of RULE
replaced by the params plist ROW, both as text. It signals when ROW leaves a
shipped key out or at its value, or names one the entry lacks: the runner sees
only that the table changed as a whole, which one key would satisfy."
  (format nil "(let* ((rule '~A)
                      (shipped (rest (assoc rule old)))
                      (row '~A))
                 (loop for (key value) on shipped by #'cddr
                       when (equalp value (getf row key value))
                         do (error \"Perturbing ~~S leaves ~~S as shipped.\" rule key))
                 (loop for (key) on row by #'cddr
                       unless (get-properties shipped (list key))
                         do (error \"Perturbing ~~S names ~~S, not a shipped key.\"
                                   rule key))
                 (acons rule row (remove rule old :key #'first)))"
          rule row))

(defparameter *keymaps*
  '(("root" "orrery.wm::*root-keymap*")
    ("switcher" "orrery.commands::*switcher-keymap*")
    ("reach" "orrery.commands::*reach-keymap*")
    ("passthrough" "orrery.commands::*passthrough-keymap*")
    ("split-mode" "orrery.commands::split-mode")
    ("group-mode" "orrery.commands::group-mode")
    ("resize-mode" "orrery.commands::resize-mode")
    ("shape-mode" "orrery.commands::shape-mode")
    ("selection-mode" "orrery.commands::selection-mode")
    ("layout-rule-mode" "orrery.commands::layout-rule-mode")
    ("shell-mode" "orrery.commands::shell-mode")
    ("project-mode" "orrery.commands::project-mode"))
  "(NAME VARIABLE) of every keymap the shipped config binds keys in: the commands
layer's defkeymaps, whose root keymap variable lives in src/wm/seat.lisp. Not
root-keys-mode, which is empty already.")

(defparameter *perturbations*
  `(("rules" "orrery.wm::*rules*" "(reverse old)")
    ("default-rule" "orrery.wm::*default-rule*" "'orrery.model:share-v")
    ("new-window-policy" "orrery.wm::*new-window-policy*" ":last")
    ("new-window-floats-p" "orrery.wm:*new-window-floats-p*" "(constantly nil)")
    ("terminal" "orrery.commands::*terminal*"
     "(lambda (&key directory command) (declare (ignore directory command)) (error \"orrery perturb: a test used the shipped *terminal*\"))")
    ("editor" "orrery.commands::*editor*" "\"orrery-perturb-editor\"")
    ("file-manager" "orrery.commands::*file-manager*" "\"orrery-perturb-file-manager\"")
    ("project-file-source" "orrery.commands::*project-file-source*"
     "'(\"orrery-perturb-project-files\")")
    ("file-actions" "orrery.commands::*file-actions*" "nil")
    ("cursor-theme" "orrery.wm::*cursor-theme*" "'(\"Adwaita\" . 32)")
    ("client-maximize" "orrery.wm:*client-maximize*" "(not old)")
    ("activation-wait" "orrery.wm:*activation-wait*" "7")
    ("style" "orrery.wm::*style*" ,*style-form*)
    ("entry-policy" "orrery.commands::*entry-policy*" ":after-recent")
    ("jump-behind-hold" "orrery.commands:*jump-behind-hold*" ":refuse")
    ("rule-defaults-master-stack" "orrery.model:*rule-defaults*"
     ,(rule-defaults-form "orrery.model:master-stack"
                          "(:ratio 3/7 :left-max 1)"))
    ("rule-defaults-run-h" "orrery.model:*rule-defaults*"
     ,(rule-defaults-form "orrery.model:run-h"
                          "(:width 2/7 :margin 17 :duration 70 :easing :linear
                           :column-rule orrery.model:tabbed)"))
    ("rule-defaults-accordion" "orrery.model:*rule-defaults*"
     ,(rule-defaults-form "orrery.model:accordion"
                          "(:duration 130 :easing :cubic-in-out)"))
    ("resize-step" "orrery.commands::*resize-step*" "1/10")
    ("column-width-presets" "orrery.commands:*column-width-presets*" "'(3/7 1 9/5)")
    ("pads" "orrery.commands:*pads*"
     "(list (orrery.commands::make-pad-definition :name \"pad\" :match (constantly t) :box (list 0 0 1 1) :spawn (lambda () (error \"orrery perturb: a test launched the shipped *pads*\"))))")
    ("default-pad-box" "orrery.commands:*default-pad-box*"
     "(list 1/10 1/10 4/5 4/5)")
    ("minimum-share" "orrery.model::*minimum-share*" "1/10")
    ("drop-band-width" "orrery.model:*drop-band-width*" "37")
    ("drop-hint-colours" "orrery.model:*drop-hint-colours*"
     "'(:beside #x102030ff :band #x203040ff :join #x304050ff :swap #x405060ff :float #x506070ff)")
    ("drop-grabbed-colour" "orrery.model:*drop-grabbed-colour*" "#x605040ff")
    ("drop-outline-width" "orrery.model:*drop-outline-width*" "5")
    ("drag-threshold" "orrery.model:*drag-threshold*" "13")
    ("cancel-keys" "orrery.wm::*cancel-keys*" "(list (orrery.model:parse-key \"F11\"))")
    ("binding-super-shift-mouse-left" "orrery.wm::*root-keymap*"
     "(orrery.model:keymap-unbind old (orrery.model:parse-key \"Super+Shift+MouseLeft\"))")
    ("binding-super-alt-mouse-left" "orrery.wm::*root-keymap*"
     "(orrery.model:keymap-unbind old (orrery.model:parse-key \"Super+Alt+MouseLeft\"))")
    ("binding-super-u" "orrery.wm::*root-keymap*"
     "(orrery.model:keymap-unbind old (orrery.model:parse-key \"Super+u\"))")
    ("binding-super-shift-u" "orrery.wm::*root-keymap*"
     "(orrery.model:keymap-unbind old (orrery.model:parse-key \"Super+Shift+u\"))")
    ("binding-super-ctrl-shift-u" "orrery.wm::*root-keymap*"
     "(orrery.model:keymap-unbind old (orrery.model:parse-key \"Super+Ctrl+Shift+u\"))")
    ("binding-super-ctrl-u" "orrery.wm::*root-keymap*"
     "(orrery.model:keymap-unbind old (orrery.model:parse-key \"Super+Ctrl+u\"))")
    ("scroll-threshold" "orrery.wm:*scroll-threshold*" "77")
    ("scroll-cooldown" "orrery.wm:*scroll-cooldown*" "400")
    ("idle-timeout" "orrery.wm:*idle-timeout*" "450000")
    ("message-seconds" "orrery.wm:*message-seconds*" "7")
    ("notification-wait" "orrery.session:*notification-wait*" "3")
    ("show-context-name" "orrery.session:*show-context-name*" "t")
    ("lock-wait" "orrery.session:*lock-wait*" "3")
    ("linger-margin" "orrery.wm:*linger-margin*" "7")
    ("classifier-budget" "orrery.wm:*classifier-budget*" "7")
    ("double-click-interval" "orrery.wm:*double-click-interval*" "37")
    ("read-deadline" "orrery.session:*read-deadline*" "3")
    ("write-deadline" "orrery.session:*write-deadline*" "5/2")
    ("line-limit" "orrery.session:*line-limit*" "1000")
    ("call-timeout" "orrery.session:*call-timeout*" "3")
    ("join-floor" "orrery.session:*join-floor*" "3")
    ("subscriber-limit" "orrery.session:*subscriber-limit*" "7")
    ("queue-limit" "orrery.session:*queue-limit*" "300")
    ("project-registry-file" "orrery.session:*project-registry-file*"
     "\"/nonexistent/orrery-perturb/projects.lisp\"")
    ("project-json-export-file" "orrery.session:*project-json-export-file*"
     "\"/nonexistent/orrery-perturb/projects.json\"")
    ("project-toml-export-file" "orrery.session:*project-toml-export-file*" "nil")
    ,@(loop for (name variable) in *keymaps*
            collect (list (format nil "keymap-~A" name) variable *emptied-keymap-form*)))
  "(NAME VARIABLE FORM): the child sets VARIABLE, a package-qualified name, to
the value of FORM, in which OLD is the variable's shipped value.")

(defparameter *load-forms*
  '("(require :asdf)" "(asdf:load-system \"orrery/integration\")")
  "The --eval strings that load orrery and both suites into a child.")

(defun perturbation-form (variable form)
  "The --eval string that sets VARIABLE to FORM's value and checks that it
changed."
  (format nil "(let* ((old (symbol-value '~A)) (new ~A))
                 (setf (symbol-value '~0@*~A) new)
                 (when (equalp old new) (error \"Perturbing ~0@*~A changed nothing.\")))"
          variable form))

(defparameter *suites* '(:unit :integration)
  "The suites a child runs, fast first, so a diagnosis reads top-down.")

(defun child-forms (perturbations)
  "The --eval strings of a child that makes PERTURBATIONS, (NAME VARIABLE FORM)
entries, and runs every suite in *SUITES*, quitting non-zero if any failed.

The suites go through MAPCAR inside EVERY: every over the suite list itself
would stop at the first failing suite, and the integration run behind a red unit
suite then never happens without the transcript saying so (ISS-034). A perturbed
run has to report on both, or POL-002's evidence is half collected whenever a
slice ends on a known red."
  (append *load-forms*
          (loop for (nil variable form) in perturbations
                collect (perturbation-form variable form))
          (list (concatenate 'string
                  "(uiop:quit (if (every #'identity (mapcar (lambda (suite) "
                  "(handler-case (progn (orrery/tests:run-suite suite) t) "
                  "(error (condition) (format t \"~&~A~%\" condition) nil))"
                  ") '" (prin1-to-string *suites*) ")) 0 1))"))))

(defun log-file (name)
  "Where the child of perturbation NAME writes its output."
  (let ((directory (sb-ext:posix-getenv "TMPDIR")))
    (format nil "~A/orrery-perturb-~A.log"
            (if (plusp (length directory)) directory "/tmp") name)))

(defun failure-header-name (text)
  "The test name of LINE, if it opens a failure in a FiveAM transcript:
\"NAME in SUITE\", then a description in brackets or \" []:\"; else NIL."
  (let* ((line (string-left-trim " " text))
         (name-end (position #\Space line))
         (in-end (and name-end (< (+ name-end 4) (length line))
                      (string= " in " line :start2 name-end :end2 (+ name-end 4))
                      (position-if (lambda (char) (member char '(#\Space #\:))) line
                                   :start (+ name-end 4)))))
    (and in-end
         (every (lambda (char) (or (upper-case-p char) (digit-char-p char) (char= char #\-)))
                (subseq line 0 name-end))
         (subseq line 0 in-end))))

(defun failed-tests (log)
  "The names of the tests LOG, a FiveAM transcript, reports as failed."
  (with-open-file (in log)
    (remove-duplicates
     (loop for line = (read-line in nil)
           while line
           for name = (failure-header-name line)
           when name collect name)
     :test #'string= :from-end t)))

(defun run-child (forms log)
  "Run a child sbcl that evaluates FORMS, the --eval strings, writing its output
to LOG; true when it exits with status zero."
  (let ((registry (format nil "~A:~Avendor//" (namestring *root*) (namestring *root*))))
    (zerop (sb-ext:process-exit-code
            (sb-ext:run-program
             "env" `(,(format nil "CL_SOURCE_REGISTRY=~A" registry)
                     "sbcl" "--noinform" "--non-interactive"
                     ,@(loop for form in forms append (list "--eval" form)))
             :search t :input nil :output log :if-output-exists :supersede
             :error :output)))))

(let* ((only (second sb-ext:*posix-argv*))
       (selected (remove-if-not (lambda (entry) (or (null only) (string= only (first entry))))
                                *perturbations*))
       (log (log-file (or only "all"))))
  (when (null selected)
    (format t "~&No perturbation named ~S.~%" only)
    (sb-ext:exit :code 2 :abort t))
  (let ((passed (run-child (child-forms selected) log)))
    (format t "~&~A: ~:[FAIL~;pass~]~%" (or only "all") passed)
    (unless passed
      (format t "  failed tests: ~{~A~^, ~}~%  log: ~A~%" (failed-tests log) log))
    (sb-ext:exit :code (if passed 0 1) :abort t)))
