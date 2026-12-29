;;;; Finding programs, checking what is launched before anything starts, and waiting
;;;; for what was.
;;;; See SL-053 design § Launch primitive and errors.

(in-package #:orrery.session)

(defun absolute-text-p (text)
  "True when the native namestring TEXT starts at the root."
  (uiop:string-prefix-p "/" text))

(defun path-from (directory path)
  "PATH, native text, as seen from DIRECTORY: itself when absolute."
  (if (absolute-text-p path) path (uiop:strcat directory "/" path)))

(defun file-mode (path)
  "The mode of the file at PATH, a literal native namestring, or NIL when there
is none."
  (ignore-errors
   (sb-posix:stat-mode (sb-posix:stat (orrery.projects:native-pathname path)))))

(defun executable-p (path type)
  "True when the file at PATH, a literal native namestring, is of TYPE, a file type
of its mode, and this process may execute it: for a directory, enter it."
  (let ((mode (file-mode path)))
    (and mode
         (= type (logand sb-posix:s-ifmt mode))
         (ignore-errors
          (sb-posix:access (orrery.projects:native-pathname path) sb-posix:x-ok)
          t))))

(defun program-file-p (path)
  "True when PATH, a native namestring, is a regular file this process may run."
  (executable-p path sb-posix:s-ifreg))

(defun paths-on-path (name &optional directory)
  "Where PATH looks for NAME, in order. With DIRECTORY, a relative or empty entry
is taken from it, as exec does in a child that has changed there; without, such
entries are passed over."
  (loop for entry in (uiop:split-string (or (uiop:getenv "PATH") "") :separator ":")
        when (or directory (absolute-text-p entry))
          collect (uiop:strcat (path-from directory entry) "/" name)))

(defun program-on-path (name &optional directory)
  "The path of the first program called NAME where PATH looks (see
PATHS-ON-PATH), or NIL."
  (find-if #'program-file-p (paths-on-path name directory)))

(defun program-word (name directory)
  "The word to launch the program NAME by in DIRECTORY: the path found on PATH
now, since env would search the client's, or else NAME."
  (or (program-on-path name directory) name))

(defun program-problem (name directory)
  "Why a child in DIRECTORY cannot run the program NAME, a pathname if it holds a
slash and else searched for on PATH; NIL when it can, and then, as a second
value, the word to run it by: NAME with a slash, or else the path found."
  (let* ((slash (find #\/ name))
         (paths (if slash
                    (list (path-from directory name))
                    (paths-on-path name directory)))
         (found (find-if #'program-file-p paths)))
    (cond (found (values nil (if slash name found)))
          ((some #'file-mode paths) "is not executable")
          (t "was not found"))))

(define-condition program-unusable (simple-error)
  ((program :initarg :program :reader unusable-program)
   (why :initarg :why :reader unusable-why))
  (:documentation "A program that cannot be run: PROGRAM, as it was asked for, and WHY."))

(defun program-unusable (program why &optional (control "orrery: the program ~S ~A."))
  "Signal PROGRAM-UNUSABLE for PROGRAM and WHY, which CONTROL formats."
  (error 'program-unusable :program program :why why
                           :format-control control
                           :format-arguments (list program why)))

(defun require-programs (programs)
  "Signal PROGRAM-UNUSABLE for the first of PROGRAMS, names, that PATH does not hold."
  (dolist (program programs)
    (unless (program-on-path program)
      (program-unusable program "is not on PATH"))))

(defun check-spawn-input (ok input requirement)
  "Signal that SPAWN's INPUT fails REQUIREMENT, unless OK."
  (unless ok
    (error "orrery: spawn's ~A ~A." input requirement)))

(defun word-p (word)
  "True when WORD can be passed to a program: a string without NUL."
  (and (stringp word) (not (find (code-char 0) word))))

(defun directory-text-p (directory)
  "True when DIRECTORY is the absolute native path, as text, of a directory this
process may enter."
  (and (word-p directory)
       (absolute-text-p directory)
       (executable-p directory sb-posix:s-ifdir)))

(defun checked-argv (command directory)
  "The argv SPAWN launches COMMAND with in DIRECTORY, or in the WM's own for NIL.
A string is a shell command, and is not looked into. A list or vector of words is
answered as a list, word for word, once its first names a program that can be run
from there. The program, or a shell command's sh, is given as PROGRAM-PROBLEM gives
it, since what runs the argv may have another PATH. Signals PROGRAM-UNUSABLE for a
program that cannot be run, and another error for a malformed command or a
DIRECTORY that cannot be used."
  (check-spawn-input (or (null directory) (directory-text-p directory)) "directory"
                     "must be NIL or the absolute path of a directory that can be entered")
  (let ((from (or directory (uiop:native-namestring (uiop:getcwd)))))
    (if (stringp command)
        (list (program-word "sh" from) "-c" command)
        (let ((argv (and (or (vectorp command) (alexandria:proper-list-p command))
                         (coerce command 'list))))
          (check-spawn-input (and argv (every #'word-p argv))
                             "command"
                             "must be a string, or a nonempty list or vector of strings without NUL")
          (multiple-value-bind (problem program) (program-problem (first argv) from)
            (when problem
              (program-unusable (first argv) problem "orrery: spawn's program ~S ~A."))
            (cons program (rest argv)))))))

(defun exit-code-within (seconds process)
  "The exit code of PROCESS, one of UIOP:LAUNCH-PROGRAM's, which is killed when it has
not ended after SECONDS; and as a second value whether it was. It is gone on return.
Looks again and again, since SBCL has no wait for a process with a time limit."
  (loop with deadline = (deadline-after seconds)
        with killed-p = nil
        while (uiop:process-alive-p process)
        do (unless (plusp (seconds-until deadline))
             (uiop:terminate-process process :urgent t)
             (setf killed-p t))
           (sleep 1/50)
        finally (return (values (uiop:wait-process process) killed-p))))
