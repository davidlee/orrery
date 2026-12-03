;;;; Seats: the L2 accessors on hand-built records. No compositor, no
;;;; requests sent. See design § Focus and § State (L2).

(in-package #:orrery/tests)

(def-suite* seat :in :unit)

(defun wm-with-seats (&rest seats)
  "A WM holding SEATS, built by hand: (make-instance 'wm) needs no initargs."
  (let ((wm (make-instance 'wm)))
    (setf (wm-seats wm) seats)
    wm))

(test current-seat-prefers-bound-seat
  (let* ((a (make-seat :seat-a))
         (b (make-seat :seat-b))
         (wm (wm-with-seats a b)))
    ;; both seats are live (EX-3): not removed, and defaulting to the root keymap
    (is (not (seat-removed-p a)))
    (is (not (seat-removed-p b)))
    (is (eq '*root-keymap* (seat-keymap a)))
    (is (eq '*root-keymap* (seat-keymap b)))
    ;; outside a press, the primary seat is the first live one: B is not chosen
    (is (eq a (current-seat wm)))
    ;; during a press, the bound *seat* wins
    (let ((*seat* b))
      (is (eq b (current-seat wm))))
    ;; ... and *seat* is NIL outside a press again
    (is (null *seat*))))

(test current-seat-skips-removed
  (let* ((a (make-seat :seat-a))
         (b (make-seat :seat-b)))
    ;; the first seat removed: the next live one is primary
    (setf (seat-removed-p a) t)
    (is (eq b (current-seat (wm-with-seats a b))))
    ;; both removed: no primary seat
    (setf (seat-removed-p b) t)
    (is (null (current-seat (wm-with-seats a b))))
    ;; no seats at all: no primary seat
    (is (null (current-seat (wm-with-seats))))
    ;; a removed seat is skipped wherever it sits in arrival order
    (let ((c (make-seat :seat-c))
          (d (make-seat :seat-d)))
      (setf (seat-removed-p d) t)
      (is (eq c (current-seat (wm-with-seats a c d)))))))

(test closed-window-falls-back-per-seat
  (let* ((a (make-seat :seat-a))
         (b (make-seat :seat-b))
         (wm (wm-with-seats a b)))
    ;; seat A's history reads (w1 w2 w3): focus w3, then w2, then w1
    (focus-window a 'w3)
    (focus-window a 'w2)
    (focus-window a 'w1)
    (is (equal '(w1 w2 w3) (seat-focus-history a)))
    ;; seat B's history reads (w1 w3): focus w3, then w1
    (focus-window b 'w3)
    (focus-window b 'w1)
    (is (equal '(w1 w3) (seat-focus-history b)))
    ;; a closed window leaves every seat's history
    (forget-window wm 'w1)
    ;; each seat falls back to the next window in its own history
    (is (eq 'w2 (seat-focus a)))
    (is (eq 'w3 (seat-focus b)))
    (is (equal '(w2 w3) (seat-focus-history a)))
    (is (equal '(w3) (seat-focus-history b)))
    ;; w1 is in neither history
    (is (not (member 'w1 (seat-focus-history a))))
    (is (not (member 'w1 (seat-focus-history b))))
    ;; forgetting a window no seat was holding changes nothing
    (forget-window wm 'never-focused)
    (is (equal '(w2 w3) (seat-focus-history a)))
    (is (equal '(w3) (seat-focus-history b)))))
