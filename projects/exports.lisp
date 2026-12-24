;;;; The exports: one schema, version 1, written as JSON and as TOML.

(in-package #:orrery.projects)

(defconstant +schema-version+ 1)

(defun project-fields (project snapshot)
  "PROJECT's fields in SNAPSHOT as a plist from name to value, the values being
those of jzon: a string, T or NIL for a boolean, a vector for an array and the
symbol NULL for what is absent."
  (flet ((optional (value) (or value 'null))
         (array-of (list) (coerce list 'vector)))
    (list "id" (%project-id project)
          "name" (%project-name project)
          "root" (optional (%project-root project))
          "active" (%project-active project)
          "description" (optional (%project-description project))
          "colour" (optional (%project-colour project))
          "additional_roots" (array-of (%project-additional-roots project))
          "related" (array-of (related-project-ids (%project-id project) snapshot)))))

(defun project-records (snapshot)
  "The fields of each project of SNAPSHOT, in declaration order."
  (loop for project in (%snapshot-projects snapshot)
        collect (project-fields project snapshot)))

;;; JSON

(defun write-json (snapshot stream)
  "Write SNAPSHOT's projects to STREAM as a JSON object."
  (com.inuoe.jzon:with-writer* (:stream stream)
    (com.inuoe.jzon:with-object*
      (com.inuoe.jzon:write-property* "version" +schema-version+)
      (com.inuoe.jzon:write-key* "projects")
      (com.inuoe.jzon:with-array*
        (dolist (fields (project-records snapshot))
          (apply #'com.inuoe.jzon:write-object* fields))))))

;;; TOML

(defun toml-string (string)
  "STRING as a TOML basic string: quote, backslash and controls escaped."
  (with-output-to-string (out)
    (write-char #\" out)
    (loop for character across string
          do (cond ((find character "\"\\") (format out "\\~C" character))
                   ((or (char< character #\Space) (char= character #\Rubout))
                    (format out "\\u~4,'0X" (char-code character)))
                   (t (write-char character out))))
    (write-char #\" out)))

(defun toml-value (value)
  "VALUE, a field's value but not an absent one, as TOML."
  (etypecase value
    (string (toml-string value))
    (vector (format nil "[~{~A~^, ~}]" (map 'list #'toml-value value)))
    (boolean (if value "true" "false"))))

(defun write-toml (snapshot stream)
  "Write SNAPSHOT's projects to STREAM as TOML tables, without absent fields."
  (format stream "version = ~D~%" +schema-version+)
  (let ((records (project-records snapshot)))
    (unless records
      (format stream "projects = []~%"))
    (dolist (fields records)
      (format stream "~%[[projects]]~%")
      (loop for (name value) on fields by #'cddr
            unless (eq value 'null)
              do (format stream "~A = ~A~%" name (toml-value value))))))
