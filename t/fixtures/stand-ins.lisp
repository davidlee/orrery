;;;; Scripts that stand in for the programs a test must not reach, such as the
;;;; user's noctalia, and that record what they were given.

(in-package #:orrery/tests)

(defun write-script (path text)
  "Write TEXT as an executable sh script at PATH."
  (write-text path (format nil "#!/bin/sh~%~A~%" text))
  (sb-posix:chmod (uiop:native-namestring path) #o700))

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
