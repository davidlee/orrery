;;;; A launcher that starts nothing: UIOP:LAUNCH-PROGRAM recorded in the same
;;;; sequence as the activation requests, so a launch's order against add_token
;;;; and the flush is read from one list; and a WM that SPAWN can run on.

(in-package #:orrery/tests)

(defparameter *spawn-requests*
  (append *activation-requests* '((:launch . uiop:launch-program)))
  "What a claimed spawn sends to the world, by the keyword REQUESTS-SENT records
each under.")

(defparameter *launched-pid* 4242
  "The pid of the process the recorded launcher answers.")

(defun recorded-process (pid)
  "A UIOP process info whose pid is PID, with no process behind it: it has ended,
with success."
  (let ((info (make-instance 'uiop/launch-program::process-info)))
    (setf (slot-value info 'uiop/launch-program::process)
          (sb-impl::make-process :pid pid :%status :exited :%exit-code 0
                                 :cookie (list 0)))
    info))

(defun spawn-sent (thunk &key on-launch signals)
  "Call THUNK with the launcher and the activation requests recorded: (values
REQUESTS THUNK's value). A launch starts nothing and answers a process of pid
*LAUNCHED-PID*, after calling ON-LAUNCH, a function of no arguments. SIGNALS
and an error that escapes THUNK are as for REQUESTS-SENT."
  (let* ((value nil)
         (requests (requests-sent
                    *spawn-requests*
                    (lambda () (setf value (funcall thunk)))
                    :signals signals
                    :results (list (cons :launch
                                         (lambda (&rest arguments)
                                           (declare (ignore arguments))
                                           (when on-launch (funcall on-launch))
                                           (recorded-process *launched-pid*)))))))
    (values requests value)))

(defun launched-argvs (requests)
  "The argv of each launch of REQUESTS, oldest first."
  (mapcar #'second (calls-named :launch requests)))

(defun read-env-words (words)
  "(values WITHHELD SETTINGS COMMAND) of WORDS, what env is given: the names it
withholds, the variables it sets, and the program and arguments it runs."
  (let ((withheld '())
        (settings '()))
    (loop (cond ((equal "-u" (first words))
                 (push (second words) withheld)
                 (setf words (cddr words)))
                ((find #\= (first words))
                 (push (pop words) settings))
                (t (return (values (nreverse withheld) (nreverse settings) words)))))))

(defun without-env-words (argv)
  "The program and arguments ARGV, a launch's, has env run."
  (nth-value 2 (read-env-words (rest argv))))

(defun private-variable-p (name)
  "True when the environment variable NAME is half of a launcher's saved pair."
  (or (uiop:string-prefix-p "ORRERY_HAD_" name)
      (uiop:string-prefix-p "ORRERY_OLD_" name)))

(defun entry-variable (entry)
  "The variable of ENTRY, a \"NAME=value\" of an environment."
  (subseq entry 0 (position #\= entry)))

(defun saved-pair (name value)
  "The variables, as CALL-WITH-ENVIRONMENT-VARIABLES takes them, with which a
launcher says that NAME was VALUE before it changed it, or absent for NIL."
  (list (cons (uiop:strcat "ORRERY_HAD_" name) (if value "1" ""))
        (cons (uiop:strcat "ORRERY_OLD_" name) value)))

(defun call-with-no-saved-variables (function)
  "Call FUNCTION with no saved pair in the environment, whatever launched this
image."
  (call-with-environment-variables
   (loop for name in (mapcar #'entry-variable (sb-ext:posix-environ))
         when (private-variable-p name)
           collect (cons name nil))
   function))

(defun make-spawnable (wm &key (activation t))
  "WM, given the display name SPAWN reads and, unless ACTIVATION is false, the
activation global."
  (setf (slot-value wm 'orrery.wm::display-name) "wayland-9")
  (when activation
    (offering-activation wm))
  wm)

(defmacro with-spawning-wm ((wm &rest keys) &body body)
  "Run BODY with WM a test WM made spawnable (MAKE-SPAWNABLE, with KEYS), whose
ids are strings as in production, running as *WM* on this thread, and no cursor
theme (STD-001) and no launcher's saved variables."
  `(let* ((,wm (make-spawnable (make-test-wm :minter (string-minter)) ,@keys))
          (*wm* ,wm)
          (*cursor-theme* nil))
     (setf (wm-thread ,wm) sb-thread:*current-thread*)
     (call-with-no-saved-variables (lambda () ,@body))))

(defun spawned-argv (&rest token)
  "The argv SPAWN launches \"cmd\" with on a spawnable WM, with TOKEN, when
given, in XDG_ACTIVATION_TOKEN."
  (append '("env" "WAYLAND_DISPLAY=wayland-9")
          (mapcar (lambda (token) (format nil "XDG_ACTIVATION_TOKEN=~A" token)) token)
          (list (program-on-path "sh") "-c" "cmd")))

(defun sent-token (requests)
  "The token REQUESTS registered with river."
  (third (first (calls-named :add-token requests))))

(defun raise-or-run-spawns (wm app-id &rest more)
  "The command lines RAISE-OR-RUN of APP-ID on WM spawned, with SPAWN stubbed; MORE
are its arguments after the command."
  (let ((spawned '()))
    (call-with-definitions
     (list (cons 'spawn (lambda (command) (push command spawned))))
     (lambda () (apply #'run-command wm #'raise-or-run app-id "start-it" more)))
    spawned))
