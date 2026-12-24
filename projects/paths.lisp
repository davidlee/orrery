;;;; Paths as literal text: lexical normalisation, containment and the native
;;;; pathname for the filesystem. Nothing here probes the disk.

(in-package #:orrery.projects)

(defun encodable-p (text)
  "True when UTF-8 can hold TEXT: no character of it is a surrogate."
  (notany (lambda (character)
            (eq (sb-unicode:general-category character) :cs))
          text))

(defun literal-text (path)
  "The text PATH, a string or pathname, stands for; NIL when it has none."
  (typecase path
    (string path)
    (pathname (ignore-errors (uiop:native-namestring path)))))

(defun home-relative (text)
  "TEXT made absolute: ~ and relative paths are taken from the home directory."
  (flet ((below-home (rest)
           (format nil "~A/~A"
                   (uiop:native-namestring (user-homedir-pathname)) rest)))
    (cond ((uiop:string-prefix-p "/" text) text)
          ((or (string= text "~") (uiop:string-prefix-p "~/" text))
           (below-home (subseq text 1)))
          (t (below-home text)))))

(defun collapse-segments (segments)
  "SEGMENTS without empty ones and dots, each .. removing the one before it."
  (let ((kept '()))
    (dolist (segment segments (reverse kept))
      (cond ((member segment '("" ".") :test #'string=))
            ((string= segment "..") (pop kept))
            (t (push segment kept))))))

(defun normalise-path (path)
  "PATH as absolute literal text with no dot segments, repeated or trailing
separators; NIL when PATH is empty, holds NUL or a surrogate, or has no literal
text."
  (let ((text (literal-text path)))
    (when (and text (plusp (length text)) (not (find (code-char 0) text))
               (encodable-p text))
      (format nil "/~{~A~^/~}"
              (collapse-segments
               (uiop:split-string (home-relative text) :separator "/"))))))

(defun usable-path (path)
  "PATH normalised; an error when it cannot be."
  (or (normalise-path path)
      (error "~S is not a usable path." path)))

(defun path-below (root path)
  "What of PATH lies below ROOT, both normalised: what follows ROOT and a slash.
NIL when PATH is not below ROOT, ROOT itself included."
  (let ((prefix (if (string= root "/") root (uiop:strcat root "/"))))
    (and (uiop:string-prefix-p prefix path)
         (< (length prefix) (length path))
         (subseq path (length prefix)))))

(defun contains-p (root path)
  "True when PATH, normalised, is ROOT or lies below it."
  (or (string= root path)
      (path-below root path)))

(defun native-pathname (text &key directory)
  "The pathname of the literal path TEXT, pattern characters and all; with
DIRECTORY, the pathname of the directory there."
  (uiop:parse-native-namestring
   (if (and directory (not (uiop:string-suffix-p text "/")))
       (uiop:strcat text "/")
       text)))
