;;;; The layer check: does any code name a package above its own layer?
;;;;
;;;; Pure functions over an explicit layer table, so that they can be run on
;;;; fixture packages as well as on the loaded system. scripts/lint.lisp runs
;;;; them over orrery's packages and files; t/layers.lisp tests them.
;;;; See design § The layer check and ADR-003.

(defpackage #:orrery/layers
  (:use #:cl)
  (:export #:*layers* #:package-violations #:source-violations
           #:tree-violations))

(in-package #:orrery/layers)

(defparameter *layers*
  '(("ORRERY.FOREIGN" . 0) ("ORRERY.MODEL" . 1) ("ORRERY.WM" . 2)
    ("ORRERY.RIVER" . 3) ("ORRERY.SESSION" . 4) ("ORRERY.COMMANDS" . 5)
    ("ORRERY" . 6))
  "Package name to layer. The facade sits above every layer.")

(defun layer-of (layers package)
  "The layer of PACKAGE in LAYERS, or NIL when it is not listed."
  (cdr (assoc (package-name package) layers :test #'string-equal)))

(defun sources-of (package)
  "The packages whose symbols PACKAGE uses or imports. Inherited ones excluded."
  (remove-duplicates
   (append (copy-list (package-use-list package))
           (loop for symbol being the present-symbols of package
                 for home = (symbol-package symbol)
                 when (and home (not (eq home package)))
                   collect home))
   :test #'eq))

(defun package-violations (layers)
  "List (PACKAGE-NAME . SOURCE-NAME) for each upward package reference.

LAYERS is an alist of (PACKAGE-NAME . LAYER), both names and layers compared
as in *layers*. One entry is returned for each package in LAYERS that exists
and that :uses, or imports a symbol from, another package in LAYERS whose
layer is higher. Both names are strings. Packages absent from LAYERS are
ignored on either side, and symbols inherited through :use do not count as
imports."
  (let ((violations '()))
    (dolist (entry layers)
      (let ((package (find-package (car entry))))
        (when package
          (dolist (source (sources-of package))
            (let ((source-layer (layer-of layers source)))
              (when (and source-layer (> source-layer (cdr entry)))
                (pushnew (cons (package-name package) (package-name source))
                         violations :test #'equal)))))))
    (nreverse violations)))

(defun symbol-constituent-p (char)
  "True when CHAR may appear in a symbol or package token in source text."
  (or (alphanumericp char)
      (find char "+-*/<>=!?%&$@^_~.")))

(defun source-violations (layers file-layer text)
  "List the upward qualified references in TEXT, each as written.

A reference is a package token naming `orrery` or `orrery.<name>` (compared
case-insensitively), not preceded by a symbol-constituent character, followed
by `:` or `::` and a symbol name. It is a violation when the token's upcased
name is in LAYERS with a layer above FILE-LAYER. TEXT is scanned, not read, so
nothing is interned."
  (let ((length (length text))
        (violations '()))
    (labels ((constituent-p (index)
               (and (< -1 index length)
                    (symbol-constituent-p (char text index))))
             (token-end (index)
               (loop while (constituent-p index) do (incf index)
                     finally (return index))))
      (loop with index = 0
            while (< index length)
            do (if (not (and (constituent-p index)
                             (not (constituent-p (1- index)))))
                   (incf index)
                   (let* ((end (token-end index))
                          (colon (when (and (< end length)
                                            (char= #\: (char text end)))
                                   (if (and (< (1+ end) length)
                                            (char= #\: (char text (1+ end))))
                                       (1+ end)
                                       end))))
                     (if (and colon (constituent-p (1+ colon)))
                         (let* ((name-end (token-end (1+ colon)))
                                (layer (cdr (assoc (subseq text index end) layers
                                                   :test #'string-equal))))
                           (when (and layer (> layer file-layer))
                             (push (subseq text index name-end) violations))
                           (setf index name-end))
                         (setf index end)))))
      (nreverse violations))))

(defun file-layer (layers directory)
  "The layer whose source lives in DIRECTORY, a pathname ending in a slash."
  (let ((name (car (last (pathname-directory directory)))))
    (cdr (assoc (format nil "ORRERY.~A" name) layers :test #'string-equal))))

(defun tree-violations (layers src-dir)
  "List human-readable strings, one per layer violation under SRC-DIR.

Every (package-violations LAYERS) entry, plus the source-violations of each
.lisp file under SRC-DIR/<dir>/, scanned with that file's layer: the layer of
package \"ORRERY.<DIR>\", upcased. Files directly in SRC-DIR are not scanned."
  (append
   (loop for (package . source) in (package-violations layers)
         collect (format nil "package ~A uses or imports from higher-layer ~A"
                         package source))
   (loop for directory in (uiop:subdirectories src-dir)
         for layer = (file-layer layers directory)
         when layer
           append (loop for file in (uiop:directory-files directory)
                        when (equal "lisp" (pathname-type file))
                          append (loop for reference
                                         in (source-violations
                                             layers layer
                                             (uiop:read-file-string file))
                                       collect (format nil "~A: ~A" file reference))))))
