;;;; Evidence that no test depends on shipped config (SL-007, design § Test
;;;; independence): change each shipped default to another legal value and run
;;;; both suites. Not part of any ASDF system, nor of the suite.
;;;;
;;;;   sbcl --script scripts/perturb-defaults.lisp [NAME]
;;;;
;;;; Each perturbation runs in a fresh child sbcl, one after another (the
;;;; integration suite needs river). The parent never loads orrery; it prints a
;;;; line per perturbation, the failed test names, and the child's log file, and
;;;; exits non-zero when any perturbation fails. NAME runs that one only.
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
                 :bar-height 31 :tab-focused (list \"#111111\" \"#eeeeee\")
                 :selection-width 5 :selection-colour \"#00ffff\"
                 :font-family \"DejaVu Sans\" :font-size 17)))
        (orrery.wm:default-style))"
  "A form, evaluated in the child, whose value is a style unlike the shipped
one; it also redefines default-style to answer it.")

(defparameter *emptied-keymap-form*
  "(let ((keymap old))
     (dolist (key (orrery.model:keymap-keys old) keymap)
       (setf keymap (orrery.model:keymap-unbind keymap key))))"
  "A form whose value is OLD, a keymap, with every binding removed and its mode
options kept.")

(defparameter *keymaps*
  '(("root" "orrery.wm::*root-keymap*")
    ("switcher" "orrery.commands::*switcher-keymap*")
    ("passthrough" "orrery.commands::*passthrough-keymap*")
    ("resize-mode" "orrery.commands::resize-mode"))
  "(NAME VARIABLE) of every keymap the shipped config defines: the commands
file's defkeymaps, whose root keymap variable lives in src/wm/seat.lisp.")

(defparameter *perturbations*
  `(("rules" "orrery.wm::*rules*" "(reverse old)")
    ("new-window-policy" "orrery.wm::*new-window-policy*" ":last")
    ("style" "orrery.wm::*style*" ,*style-form*)
    ("entry-policy" "orrery.commands::*entry-policy*" ":last")
    ("resize-step" "orrery.commands::*resize-step*" "1/10")
    ("minimum-share" "orrery.model::*minimum-share*" "1/10")
    ("cancel-keys" "orrery.wm::*cancel-keys*" "(list (orrery.model:parse-key \"F11\"))")
    ,@(loop for (name variable) in *keymaps*
            collect (list (format nil "keymap-~A" name) variable *emptied-keymap-form*)))
  "(NAME VARIABLE FORM): the child sets VARIABLE, a package-qualified name, to
the value of FORM, in which OLD is the variable's shipped value.")

(defun child-forms (variable form)
  "The --eval strings of a child that perturbs VARIABLE to FORM's value, checks
that it changed, and runs both suites."
  (list "(require :asdf)"
        "(asdf:load-system \"orrery/integration\")"
        (format nil "(let* ((old (symbol-value '~A)) (new ~A))
                       (setf (symbol-value '~0@*~A) new)
                       (when (equalp old new) (error \"The perturbation changed nothing.\")))"
                variable form)
        "(uiop:quit (if (every (lambda (suite)
                                (handler-case (progn (orrery/tests:run-suite suite) t)
                                  (error (condition) (format t \"~&~A~%\" condition) nil)))
                              '(:unit :integration))
                       0 1))"))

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

(defun run-perturbation (name variable form)
  "Run one perturbation in a child sbcl, print its line, and return true when
both suites passed."
  (let* ((log (log-file name))
         (registry (format nil "~A:~Avendor//" (namestring *root*) (namestring *root*)))
         (passed (zerop
                  (sb-ext:process-exit-code
                   (sb-ext:run-program
                    "env" `(,(format nil "CL_SOURCE_REGISTRY=~A" registry)
                            "sbcl" "--noinform" "--non-interactive"
                            ,@(loop for form in (child-forms variable form)
                                    append (list "--eval" form)))
                    :search t :input nil :output log :if-output-exists :supersede
                    :error :output)))))
    (format t "~&~A: ~:[FAIL~;pass~]~%" name passed)
    (unless passed
      (format t "  failed tests: ~{~A~^, ~}~%  log: ~A~%" (failed-tests log) log))
    passed))

(let* ((only (second sb-ext:*posix-argv*))
       (selected (remove-if-not (lambda (entry) (or (null only) (string= only (first entry))))
                                *perturbations*)))
  (when (null selected)
    (format t "~&No perturbation named ~S.~%" only)
    (sb-ext:exit :code 2 :abort t))
  (sb-ext:exit :code (if (every #'identity
                                (mapcar (lambda (entry) (apply #'run-perturbation entry))
                                        selected))
                         0 1)
               :abort t))
