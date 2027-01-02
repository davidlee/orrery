;;;; Write contrib/noctalia/keys/icons/, a file for each of *LAYOUT-ICONS*: what the
;;;; noctalia plugin shows. Run by `just layout-icons`; a unit test compares them.

(let ((directory (asdf:system-relative-pathname "orrery" "contrib/noctalia/keys/icons/")))
  (ensure-directories-exist directory)
  (mapc #'delete-file (uiop:directory-files directory "*.svg"))
  (loop for (rule icon) on orrery.model:*layout-icons* by #'cddr
        do (with-open-file (out (merge-pathnames (format nil "~(~A~).svg" rule) directory)
                                :direction :output)
             (write-string (orrery.model:icon-svg icon) out))))
