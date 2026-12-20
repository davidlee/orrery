;;;; The keymap query (IMP-193): a keymap's binds as the socket serves them.

(in-package #:orrery/tests)

(def-suite* keymap-query :in :unit)

(defun described-command (number)
  "Do a thing.
At length, over another line."
  number)

(defvar *test-described-keymap* (empty-keymap))

(defun define-described-keymap ()
  "Set *TEST-DESCRIBED-KEYMAP* to binds of each kind of target."
  (defkeymap *test-described-keymap*
    ("Super+f" (lambda () :ran))
    "Numbers"
    ("Super+1" "1" (described-command 1))
    "Modes"
    ("Super+s" *test-sticky-keymap*)))

(test the-keymap-query-describes-each-command-under-its-heading
  (define-described-keymap)
  (flet ((described (item)
           (list (item-field item "heading") (array-list (item-field item "keys"))
                 (item-field item "command")
                 (array-list (item-field item "arguments"))
                 (item-field item "summary"))))
    (is (equal `(("Numbers" ("Super+1" "1") "described-command" ("1") "Do a thing.")
                 ("Modes" ("Super+s") "*test-sticky-keymap*" ()
                          "A sticky keymap: held bits 0.")
                 (null ("Super+f") null () null))
               (mapcar #'described
                       (served-items nil "keymap"
                                     :arguments '("*test-described-keymap*")))))))

(test the-keymap-query-gives-the-whole-documentation-too
  (define-described-keymap)
  (is (equal (documentation 'described-command 'function)
             (item-field (first (served-items nil "keymap"
                                              :arguments '("*test-described-keymap*")))
                         "doc"))))

(test a-keymap-line-is-heading-keys-command-arguments-summary
  (define-described-keymap)
  (is (equal (tab-joined "Numbers" "Super+1 1" "described-command" "1" "Do a thing.")
             (first (served-items nil "keymap" :lines-p t
                                  :arguments '("*test-described-keymap*"))))))

(test the-keymap-query-describes-the-root-keymap-by-default
  (with-test-root ((test-keymap "Super+a" 'foo))
    (is (equal '("foo")
               (mapcar (lambda (item) (item-field item "command"))
                       (served-items nil "keymap"))))))

(test the-keymap-query-refuses-a-name-no-keymap-has
  (is (equal "refused"
             (gethash "err" (served-reply nil "keymap"
                                          :arguments '("no-such-keymap"))))))
