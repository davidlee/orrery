;;;; Application roles: the file manager, editor and terminal that every command
;;;; launching one reads (SL-053 design § Application roles and launching).

(in-package #:orrery.commands)

;;; Settings, read at each use

(defvar *file-manager* "xdg-open"
  "The file manager: a program, a nonempty list of a program and its arguments,
either of which the directory is appended to as one argument, or a function, or
the name of one, taking :DIRECTORY and returning an argv.")

(defvar *editor* 'terminal-editor
  "The editor: a program, a nonempty list of a program and its arguments, either
of which a file, when there is one, is appended to, or a function, or the name of
one, taking :DIRECTORY and :FILE, each a string or NIL, and returning an argv.")

(defvar *terminal* 'foot-terminal
  "The terminal adapter: a function, or the name of one, taking :DIRECTORY, an
absolute path or NIL, and :COMMAND, a list or NIL, which returns two values, the
argv that opens the terminal and its window's app ID. It launches nothing.")

;;; Terminal adapters

(defun working-directory-option (directory)
  "The option foot and ghostty take DIRECTORY by, when there is one."
  (and directory (list (uiop:strcat "--working-directory=" directory))))

(defun foot-terminal (&key directory command)
  "Foot's argv, and its app ID."
  (values (append '("foot" "--app-id=foot")
                  (working-directory-option directory)
                  command)
          "foot"))

(defun ghostty-terminal (&key directory command)
  "Ghostty's argv, and its app ID."
  (values (append '("ghostty" "--class=com.mitchellh.ghostty")
                  (working-directory-option directory)
                  (and command (cons "-e" command)))
          "com.mitchellh.ghostty"))

(defun kitty-terminal (&key directory command)
  "Kitty's argv, and its app ID."
  (values (append '("kitty" "--app-id" "kitty")
                  (and directory (list "--directory" directory))
                  command)
          "kitty"))

;;; From a setting to an argv; SPAWN checks the rest

(defun function-designator-p (value)
  (or (functionp value) (and (symbolp value) (fboundp value))))

(defun require-argv (source argv)
  "ARGV, or an error naming SOURCE when it is not a nonempty list or vector: SPAWN
would run a string as a shell command."
  (unless (typep argv '(or cons (and vector (not string) (not (vector * 0)))))
    (error "orrery: ~(~A~) must be a nonempty list or vector of strings." source))
  argv)

(defun role-argv (setting operands &rest keys)
  "The argv for the role SETTING names: its program or argv with OPERANDS
appended, or what its function returns for KEYS."
  (let ((value (symbol-value setting)))
    (cond ((function-designator-p value)
           (require-argv (format nil "what ~A returns" setting) (apply value keys)))
          ((or (stringp value) (and (consp value) (alexandria:proper-list-p value)))
           (append (alexandria:ensure-list value) operands))
          (t (error "orrery: ~(~A~) must be a program, a nonempty argv list or a function."
                    setting)))))

(defun terminal-argv (&key directory command)
  "The argv and app ID *TERMINAL* gives for COMMAND in DIRECTORY, COMMAND being
checked first, so that a program that cannot run opens no terminal."
  (let ((command (and command
                      (checked-argv (require-argv "open-terminal's command" command)
                                    directory))))
    (unless (function-designator-p *terminal*)
      (error "orrery: *terminal* must be a terminal adapter, a function."))
    (multiple-value-bind (argv app-id)
        (funcall *terminal* :directory directory :command command)
      (unless (and (stringp app-id) (plusp (length app-id)))
        (error "orrery: the app ID *terminal* returns must be a nonempty string."))
      (values (require-argv "the argv *terminal* returns" argv) app-id))))

(defun open-terminal (&rest options
                      &key directory command attributes match app-id lifetime)
  "Open a terminal in DIRECTORY, running COMMAND, an argv, or else its shell, and
return the launched process. ATTRIBUTES, MATCH, APP-ID and LIFETIME claim its
window as SPAWN's do; with any of them and no APP-ID, the adapter's is used."
  (declare (ignore attributes match app-id lifetime))
  (multiple-value-bind (argv terminal-app-id)
      (terminal-argv :directory directory :command command)
    (let ((claim (alexandria:remove-from-plist options :directory :command)))
      ;; the first of two :app-id wins: the caller's
      (apply #'spawn argv :directory directory
             (and claim (append claim (list :app-id terminal-app-id)))))))

;;; The stock editor

(defun split-words (text)
  "EDITOR's TEXT as a list of words: unquoted whitespace separates, quotes and
backslashes quote as sh's do, and nothing is expanded. What would need a shell is
an error."
  (with-input-from-string (in text)
    (let ((words '())
          (word nil))
      (labels ((fail (problem) (error "orrery: EDITOR has ~A." problem))
               (next (problem) (or (read-char in nil) (fail problem)))
               (open-word () (or word (setf word (make-string-output-stream))))
               (add (char) (write-char char (open-word)))
               (close-word ()
                 (when word
                   (push (get-output-stream-string (shiftf word nil)) words))))
        (loop for char = (read-char in nil)
              while char
              do (case char
                   ((#\Space #\Tab #\Newline #\Return #\Page) (close-word))
                   ((#\| #\& #\; #\< #\> #\( #\))
                    (fail (format nil "an unquoted ~A" char)))
                   (#\\ (add (next "a trailing backslash")))
                   ((#\' #\")
                    (open-word)
                    (loop for inner = (next "an open quote")
                          until (char= inner char)
                          do (add (if (and (char= char #\") (char= inner #\\)
                                           (find (peek-char nil in nil) #.(format nil "$`\"\\~%")))
                                      (read-char in)
                                      inner))))
                   (t (add char))))
        (close-word)
        (nreverse words)))))

(defun terminal-editor (&key directory file)
  "The stock editor: EDITOR's words, or vi when it holds none, then FILE, run in
the terminal."
  (values (terminal-argv
           :directory directory
           :command (append (or (split-words (or (uiop:getenv "EDITOR") "")) '("vi"))
                            (and file (list file))))))

;;; The launches the commands share

(defun launch-editor (&key directory file)
  "Open the editor in DIRECTORY, on FILE when there is one."
  (spawn (role-argv '*editor* (and file (list file)) :directory directory :file file)
         :directory directory))

(defun launch-file-manager (directory)
  "Open the file manager on DIRECTORY, which is also its working directory."
  (spawn (role-argv '*file-manager* (list directory) :directory directory)
         :directory directory))

(defun containing-directory (file)
  "The directory of FILE, an absolute normalised path, as text: \"/\" for a file
under \"/\"."
  (subseq file 0 (max 1 (position #\/ file :from-end t))))

;;; Commands, safe to call from any thread

(defcommand spawn-terminal ()
  "Start a terminal, in the current project's directory when it has a usable one."
  (with-programs ('spawn-terminal)
    (open-terminal :directory (current-working-directory))))

(defcommand open-project-editor ()
  "Open the editor, in the current project's directory when it has a usable one."
  (with-programs ('open-project-editor)
    (launch-editor :directory (current-working-directory))))

(defcommand open-project-files ()
  "Open the file manager on the current project's directory, or else on the home
directory."
  (with-programs ('open-project-files)
    (launch-file-manager (or (current-working-directory)
                             (orrery.projects:usable-path "~")))))

(defcommand edit-projects ()
  "Open the file of project declarations in the editor, having made its directory."
  (let* ((file (orrery.projects:usable-path *project-registry-file*))
         (directory (containing-directory file)))
    (ensure-directories-exist
     (orrery.projects:native-pathname directory :directory t))
    (with-programs ('edit-projects)
      (launch-editor :directory directory :file file))))
