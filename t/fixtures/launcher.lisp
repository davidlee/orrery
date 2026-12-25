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
  "A UIOP process info whose pid is PID, with no process behind it."
  (let ((info (make-instance 'uiop/launch-program::process-info)))
    (setf (slot-value info 'uiop/launch-program::process)
          (sb-impl::make-process :pid pid :%status :exited :cookie (list nil)))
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

(defun without-env-words (argv)
  "The program and arguments ARGV, a launch's, has env run: what follows env, the
names it withholds and the variables it sets."
  (loop for words = (rest argv) then (if (equal "-u" (first words))
                                         (cddr words)
                                         (rest words))
        while (or (equal "-u" (first words)) (find #\= (first words)))
        finally (return words)))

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
theme (STD-001)."
  `(let* ((,wm (make-spawnable (make-test-wm :minter (string-minter)) ,@keys))
          (*wm* ,wm)
          (*cursor-theme* nil))
     (setf (wm-thread ,wm) sb-thread:*current-thread*)
     ,@body))
