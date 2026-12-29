;;;; Scripts that stand in for the programs a test must not reach, such as the
;;;; user's noctalia, and that record what they were given.

(in-package #:orrery/tests)

(defun write-script (path text)
  "Write TEXT as an executable sh script at PATH."
  (write-text path (format nil "#!/bin/sh~%~A~%" text))
  (sb-posix:chmod (uiop:native-namestring path) #o700))

(defun write-line-script (path record line &optional (body ""))
  "Write at PATH a script that adds to the file RECORD a line of what LINE, words of
sh, expand to, and then does BODY."
  (write-script path (format nil "echo ~A >>'~A'~%~A"
                             line (uiop:native-namestring record) body)))

(defun recorded-words (file)
  "The words a stand-in wrote to FILE, each ended by NUL."
  (butlast (uiop:split-string (uiop:read-file-string file :external-format :utf-8)
                              :separator (list (code-char 0)))))

(defun write-recorder (path record)
  "Write at PATH a stand-in that leaves in the file RECORD its working directory,
WAYLAND_DISPLAY, XDG_ACTIVATION_TOKEN and then each of its arguments."
  (write-script path (format nil "printf '%s\\0' \"$(pwd -P)\" \"${WAYLAND_DISPLAY-}\" ~
                                  \"${XDG_ACTIVATION_TOKEN-}\" \"$@\" >'~A'"
                             (uiop:native-namestring record))))

(defun noctalia-records (directory)
  "Where the recording noctalia of DIRECTORY keeps its calls, a file for each."
  (uiop:merge-pathnames* "noctalia-calls/" directory))

(defun install-recording-noctalia (directory)
  "Make DIRECTORY's bin/noctalia, a script that records its arguments under
DIRECTORY and does nothing else, unless it is there already. Return bin/ as text,
for the head of a PATH."
  (let ((script (uiop:merge-pathnames* "bin/noctalia" directory))
        (records (ensure-directories-exist (noctalia-records directory))))
    (unless (probe-file (ensure-directories-exist script))
      ;; written aside and renamed, so a reader sees a whole record or none
      (write-script script (format nil "calls='~A'
name=$(date +%s%N).$$
{ [ $# -eq 0 ] || printf '%s\\0' \"$@\"; } >\"$calls/.$name\" &&
  mv \"$calls/.$name\" \"$calls/$name\"" (unslashed records))))
    (directory-of script)))

(defun recorded-noctalia-calls (directory)
  "The calls the recording noctalia of DIRECTORY has had, oldest first, each the
list of its arguments."
  (mapcar #'recorded-words
          (sort (remove-if (lambda (file)
                             (uiop:string-prefix-p "." (file-namestring file)))
                           (uiop:directory-files (noctalia-records directory)))
                #'string< :key #'file-namestring)))

;;; A PATH of recording stand-ins, and what a command launches.

(defparameter *stand-ins*
  '("foot" "ghostty" "kitty" "xdg-open" "wl-copy" "vi" "ed" "fm" "term"))

(defun link-program (name directory)
  "Put the program NAME, as PATH gives it now, in DIRECTORY, a PATH's entry as text."
  (sb-posix:symlink (program-on-path name) (format nil "~A/~A" directory name)))

(defun call-with-stand-ins (function)
  "Call FUNCTION with a fresh directory whose bin/ is the whole PATH: a recorder
for each of *STAND-INS*, leaving NAME.record in the directory, and env. HOME is
its home/."
  (let ((root (fresh-temporary-directory "orrery-applications")))
    (dolist (name *stand-ins*)
      (let ((path (merge-pathnames (uiop:strcat "bin/" name) root)))
        (ensure-directories-exist path)
        (write-recorder path (stand-in-record root name))))
    (link-program "env" (unslashed (merge-pathnames "bin/" root)))
    (ensure-directories-exist (merge-pathnames "home/" root))
    (unwind-protect
         (with-environment-variable ("PATH" (unslashed (merge-pathnames "bin/" root)))
           (with-environment-variable ("HOME" (unslashed (merge-pathnames "home/" root)))
             (funcall function root)))
      (uiop:delete-directory-tree root :validate t :if-does-not-exist :ignore))))

(defun stand-in-record (root name)
  (merge-pathnames (uiop:strcat name ".record") root))

(defmacro with-stand-ins ((root &optional (wm (gensym "WM"))) &body body)
  "Run BODY as CALL-WITH-STAND-INS describes, with WM a spawnable *WM* and each
role setting saved."
  `(with-saved-values (orrery.commands::*terminal* orrery.commands::*editor*
                       orrery.commands::*file-manager*)
     (with-spawning-wm (,wm)
       ,wm
       (call-with-stand-ins (lambda (,root) (declare (ignorable ,root)) ,@body)))))

(defun by-name (words)
  "WORDS, a program and its arguments, with each word that is the path PATH gives
for a program replaced by the program's name."
  (loop for word in words
        for name = (subseq word (1+ (or (position #\/ word :from-end t) -1)))
        collect (if (equal word (program-on-path name)) name word)))

(defun launches (thunk)
  "What THUNK sends: for each launch (DIRECTORY . ARGV), DIRECTORY as text or
NIL and ARGV without its env words, BY-NAME; (:ERROR TEXT) for an error that
escapes."
  (loop for (kind value . keys) in (spawn-sent thunk)
        when (eq kind :launch)
          collect (let ((directory (getf keys :directory)))
                    (cons (and directory (uiop:native-namestring directory))
                          (by-name (without-env-words value))))
        when (eq kind :error)
          collect (list :error value)))

(defun stand-in-ran (root thunk)
  "Call THUNK, which answers a launched process, and wait for it to end: the
STAND-IN-REPORT of ROOT."
  (uiop:wait-process (funcall thunk))
  (stand-in-report root))

(defun stand-in-report (root)
  "(NAME DIRECTORY . ARGUMENTS) of the stand-in under ROOT that ran, and forget
that it did."
  (loop for name in *stand-ins*
        for record = (stand-in-record root name)
        when (probe-file record)
          return (destructuring-bind (directory display token &rest arguments)
                     (recorded-words record)
                   (declare (ignore display token))
                   (delete-file record)
                   (list* name directory arguments))))
