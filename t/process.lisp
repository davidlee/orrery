;;;; A window's pid, and whether one process descends from another, decided
;;;; from stat texts and parent lookups without reading /proc.

(in-package #:orrery/tests)

(def-suite* process :in :unit)

(defun stat-text (&key (command "sh") (state "S") (parent "7"))
  "A /proc/PID/stat line for COMMAND in STATE whose parent field is PARENT; no
parent field, and nothing after it, when PARENT is NIL."
  (format nil "42 (~A) ~A~@[ ~A 42 42 0~]~%" command state parent))

;;; The stat text

(test stat-fields-start-after-the-command-whatever-it-holds
  (dolist (command (list "sh" "a b c" "(a) b) (" (format nil "a~%) b")))
    (is (equal '("S" "7" "42" "42" "0")
               (stat-fields (stat-text :command command)))
        "command ~S" command)))

(test stat-fields-of-a-text-with-no-closing-parenthesis-is-nil
  (is (null (stat-fields "42 (sh S 7")))
  (is (null (stat-fields ""))))

(test stat-parent-pid-is-the-second-field-after-the-command
  (is (eql 7 (stat-parent-pid (stat-text :command "a) 9 9")))))

(test stat-parent-pid-of-a-missing-parent-field-is-nil
  (is (null (stat-parent-pid (stat-text :parent nil))))
  (is (null (stat-parent-pid "42 (sh S 7"))))

(test stat-parent-pid-of-a-malformed-parent-field-is-nil
  (dolist (parent '("x" "7x" "7.0" "+7"))
    (is (null (stat-parent-pid (stat-text :parent parent)))
        "parent ~S" parent)))

(test stat-parent-pid-of-a-nonpositive-parent-field-is-nil
  (dolist (parent '("0" "-1"))
    (is (null (stat-parent-pid (stat-text :parent parent)))
        "parent ~S" parent)))

(test stat-text-alive-p-is-true-of-a-running-state
  (is-true (stat-text-alive-p (stat-text :state "R"))))

(test stat-text-alive-p-is-false-of-a-zombie
  (is-false (stat-text-alive-p (stat-text :state "Z"))))

(test stat-text-alive-p-is-false-of-a-stat-that-does-not-parse
  (is-false (stat-text-alive-p "42 (sh R"))
  (is-false (stat-text-alive-p "42 (sh)")))

;;; A session's own report

(test a-report-names-a-pid-and-a-display
  (is (equal '(42 "wayland-1")
             (reported-pid-and-display (format nil "42~%wayland-1")))))

(test a-report-not-yet-written-whole-names-nothing
  "The init file creates its report before it writes it, so a reader can find it empty."
  (dolist (text (list nil "" "42" (format nil "42~%") (format nil "~%wayland-1")))
    (is (null (reported-pid-and-display text)) "report ~S" text)))

;;; Descent

(test a-process-descends-from-itself
  (is-true (descends-from-p 10 10 (parent-table))))

(test a-process-descends-from-an-ancestor-up-its-chain
  (let ((parents (parent-table '(10 . 9) '(9 . 8) '(8 . 1))))
    (is-true (descends-from-p 10 8 parents))
    (is-true (descends-from-p 10 1 parents))
    (is-false (descends-from-p 8 10 parents))
    (is-false (descends-from-p 10 7 parents))))

(test the-walk-ends-at-pid-1
  (is-false (descends-from-p 10 7 (parent-table '(10 . 1) '(1 . 7)))))

(test the-walk-ends-at-a-pid-it-has-seen
  (let ((parents (parent-table '(10 . 9) '(9 . 10)))
        (lookups 0))
    (is-false (descends-from-p 10 7 (lambda (pid)
                                      (incf lookups)
                                      (funcall parents pid))))
    (is (<= lookups 2))))

(test a-pid-or-ancestor-that-is-not-a-positive-integer-descends-from-nothing
  (dolist (bad '(0 -3 nil))
    (is-false (descends-from-p bad 7 (parent-table (cons bad 7)))
              "pid ~S" bad)
    (is-false (descends-from-p 10 bad (parent-table (cons 10 bad)))
              "ancestor ~S" bad)
    (is-false (descends-from-p bad bad (parent-table)) "both ~S" bad)))

(test a-parent-that-is-not-a-positive-integer-ends-the-walk
  ;; 7.0 is = to 7, and the walk would go on past the others to 7.
  (dolist (bad '(nil 0 -3 7.0 "7"))
    (is-false (descends-from-p 10 7 (parent-table '(10 . 9) (cons 9 bad)
                                                  (cons bad 7)))
              "parent ~S" bad)))

(test the-walk-takes-at-most-limit-steps
  (let ((parents (parent-table '(10 . 9) '(9 . 8) '(8 . 7))))
    (is-true (descends-from-p 10 7 parents :limit 3))
    (is-false (descends-from-p 10 7 parents :limit 2)))
  (is-true (descends-from-p 100 36 #'1-))
  (is-false (descends-from-p 100 35 #'1-)))

;;; Ancestry

(test a-process-s-ancestry-is-itself-then-each-parent-up-to-pid-1
  (is (equal '(10 9 8 1)
             (process-ancestry 10 (parent-table '(10 . 9) '(9 . 8) '(8 . 1)
                                                '(1 . 7)))))
  (is (equal '(10) (process-ancestry 10 (parent-table)))))

(test an-ancestry-ends-at-a-pid-it-has-seen-and-at-its-limit
  (is (equal '(10 9) (process-ancestry 10 (parent-table '(10 . 9) '(9 . 10)))))
  (is (equal '(100 99 98) (process-ancestry 100 #'1- :limit 2))))

(test what-is-not-a-pid-has-no-ancestry
  (dolist (bad '(0 -3 nil "7"))
    (is (null (process-ancestry bad (parent-table (cons bad 7)))) "~S" bad)))

;;; The pid river sends

(test river-s-unreliable-pid-event-is-recorded-when-positive
  (let* ((window (proxied-window :node))
         (wm (register-windows (make-test-wm) window)))
    (is (null (window-pid window)))
    (flet ((deliver (pid)
             (deliver-window-event wm 'rwm:river-window-v1-unreliable-pid
                                   window pid)
             (window-pid window)))
      (is (eql 4321 (deliver 4321)))
      (is (null (deliver 0)))
      (is (eql 4321 (deliver 4321)))
      (is (null (deliver -1))))))
