;;;; The file picker: the files of the current project in orrery/picker, and what
;;;; to do with the one picked (SL-053 design § File picker, file actions and
;;;; optional tools). Nothing here lists files: the picker runs the source.

(in-package #:orrery.commands)

;;; Settings, read at each use

(defvar *project-file-source* '("orrery-project-files")
  "The argv prefix of the picker's source of files, a nonempty list or vector of
words, to which the root is appended. Its program is a name found on PATH, or an
absolute path. It takes the arguments, and gives the rows and pages, of
bin/orrery-project-files.")

(defun default-file-actions ()
  "The stock *FILE-ACTIONS*."
  (list (list "edit" "Open in editor" 'edit-file)
        (list "open" "Open with default app" 'open-file
              '("png" "jpg" "jpeg" "gif" "webp" "svg" "pdf" "mp4" "mkv" "webm" "mp3" "flac"))
        (list "browse-parent" "Browse its directory" 'browse-parent)
        (list "terminal-parent" "Terminal in its directory" 'terminal-parent)
        (list "copy-absolute" "Copy absolute path" 'copy-absolute)
        (list "copy-relative" "Copy relative path" 'copy-relative)))

(defvar *file-actions* (default-file-actions)
  "What can be done with a file: a list of (ID TITLE FUNCTION [EXTENSIONS]). ID
and TITLE are strings. FUNCTION, or the function it names, is called with the file
and the project's root, both absolute, and acts itself, by the launch functions or
SPAWN. An action leads the menu for a file of one of its EXTENSIONS, lower-case
strings; otherwise the menu is in this order.")

;;; The stock actions

(defun edit-file (file root)
  (launch-editor :directory root :file file))

(defun open-file (file root)
  (spawn (list "xdg-open" file) :directory root))

(defun browse-parent (file root)
  (declare (ignore root))
  (launch-file-manager (containing-directory file)))

(defun terminal-parent (file root)
  (declare (ignore root))
  (open-terminal :directory (containing-directory file)))

(defun copy-text (text root)
  (spawn (list "wl-copy" "--" text) :directory root))

(defun copy-absolute (file root)
  (copy-text file root))

(defun copy-relative (file root)
  (copy-text (orrery.projects:path-below root file) root))

;;; The menu

(defun file-extension (file)
  "What follows the last dot in FILE, in lower case, or NIL. That holds a slash,
and so is no extension any action names, when the dot is in a directory's name."
  (let ((dot (position #\. file :from-end t)))
    (and dot (string-downcase (subseq file (1+ dot))))))

(defquery file-actions ((file string))
  "The actions on FILE, the default first: those preferred for its extension, then
the rest, each in the configured order."
  (:fields (id :string) (title :string))
  (:line id title)
  (let ((extension (file-extension file)))
    (flet ((preferred-p (action)
             (member extension (fourth action) :test #'equal)))
      (loop for (id title) in (append (remove-if-not #'preferred-p *file-actions*)
                                      (remove-if #'preferred-p *file-actions*))
            collect (list :id id :title title)))))

;;; Acting on a file. The arguments come back from the picker's process, so each
;;; is checked before anything is launched.

(defun literal-file-below-p (root file)
  "True when FILE is its own normal form and lies below ROOT. Judged by the text
alone: no symbolic link is followed."
  (and (equal file (ignore-errors (orrery.projects:usable-path file)))
       (orrery.projects:path-below root file)))

(defcommand act-on-file ((root string) (file string) (action string))
  "Do ACTION, an ID of *FILE-ACTIONS*, with FILE, a file below ROOT, the project
root the picker was opened on."
  (let ((entry (assoc action *file-actions* :test #'equal)))
    (cond ((not (directory-text-p root))
           (refuse "orrery: the root ~A is no longer a directory that can be entered."
                   root))
          ((not (literal-file-below-p root file))
           (refuse "orrery: ~A is not a file below ~A." file root))
          ((not entry)
           (refuse "orrery: there is no file action ~S." action))
          (t (with-programs ((second entry))
               (funcall (third entry) file root))
             nil))))

;;; Opening the picker

(defun project-file-source ()
  "*PROJECT-FILE-SOURCE* as a list of words; an error when it is not one."
  (let ((words (coerce (require-argv '*project-file-source* *project-file-source*)
                       'list)))
    (unless (every #'stringp words)
      (error "orrery: *project-file-source* must hold only strings."))
    words))

(defun hidden-files-last-on-p ()
  "Whether the source last listed hidden files. It keeps this file while it does:
bin/orrery-project-files, which names this function, changes with it."
  (let ((state (or (uiop:getenvp "XDG_STATE_HOME")
                   (orrery.projects:usable-path "~/.local/state"))))
    (and (probe-file (orrery.projects:native-pathname
                      (uiop:strcat state "/orrery/project-files-hidden")))
         t)))

(defcommand find-project-file ()
  "Pick a file of the current project in the picker, then what to do with it.
The project's root is taken now, for the listing and for the action."
  (let* ((project (current-project))
         (root (and project (orrery.projects:project-root project))))
    (if (directory-text-p root)
        (open-picker "rows" (orrery.projects:project-name project)
                     (append (project-file-source) (list root))
                     (list "orrery" "act-on-file" root)
                     :actions '("orrery" "--json" "file-actions")
                     :asked 'find-project-file
                     :paged t
                     :flags (list (json-object "key" "ctrl+h" "arg" "hidden"
                                               "label" "hidden"
                                               "on" (hidden-files-last-on-p))))
        (refuse "orrery: no project root to list: ~A."
                (project-report (current-context))))))
