;;;; List helpers: neighbour, swap-members, same-members-p, params-with.

(in-package #:orrery/tests)

(def-suite* lists :in :unit)

;;; neighbour

(test neighbour-steps-through-the-list
  (let ((items '(a b c)))
    (is (eq 'c (neighbour items 'b :next)))
    (is (eq 'a (neighbour items 'b :previous)))
    (is (eq 'b (neighbour items 'a :next)))
    (is (eq 'b (neighbour items 'c :previous)))))

(test neighbour-without-wrap-stops-at-the-ends
  (let ((items '(a b c)))
    (is (null (neighbour items 'c :next)))
    (is (null (neighbour items 'a :previous)))))

(test neighbour-with-wrap-goes-round
  (let ((items '(a b c)))
    (is (eq 'a (neighbour items 'c :next :wrap t)))
    (is (eq 'c (neighbour items 'a :previous :wrap t)))
    ;; away from the ends wrap changes nothing
    (is (eq 'c (neighbour items 'b :next :wrap t)))))

(test neighbour-of-an-absent-item-is-nil
  (is (null (neighbour '(a b c) 'z :next)))
  (is (null (neighbour '(a b c) 'z :previous :wrap t))))

;;; cycle-after

(test cycle-after-steps-forward-wraps-and-starts-at-the-first
  (let ((items '(a b c)))
    (is (eq 'b (cycle-after items 'a)))
    (is (eq 'a (cycle-after items 'c)) "the last wraps to the first")
    (is (eq 'a (cycle-after items 'z)) "an absent item starts at the first")
    (is (eq 'a (cycle-after items nil)))
    (is (null (cycle-after '() 'a)))))

;;; swap-members

(test swap-members-exchanges-two-elements
  (is (equal '(c b a) (swap-members '(a b c) 'a 'c)))
  (is (equal '(b a c) (swap-members '(a b c) 'b 'a))))

;;; same-members-p

(test same-members-p-compares-by-identity-and-order
  (let ((a (list 1)) (b (list 2)))
    (is-true (same-members-p (list a b) (list a b)))
    (is-false (same-members-p (list a b) (list b a)))
    (is-false (same-members-p (list a) (list a b)))
    (is-false (same-members-p (list (list 1)) (list a)))
    (is-true (same-members-p '() '()))))

;;; same-set-p

(test same-set-p-compares-members-by-identity-ignoring-order
  (let ((a (list 1)) (b (list 2)) (c (list 3)))
    (is-true (same-set-p (list a b c) (list a b c)))
    (is-true (same-set-p (list a b c) (list c a b)))
    (is-true (same-set-p '() '()))
    (is-false (same-set-p (list a b) (list a b c)))
    (is-false (same-set-p (list a b c) (list a b)))
    (is-false (same-set-p (list a b) (list a c)))
    (is-false (same-set-p (list (list 1)) (list a)))))

(test same-set-p-counts-each-member-once
  (let ((a (list 1)) (b (list 2)))
    (is-false (same-set-p (list a a b) (list a b b)))
    (is-false (same-set-p (list a a) (list a b)))
    (is-false (same-set-p (list a b) (list a a)))))

;;; params-with

(test params-with-adds-a-key
  (is (equal '(:ratio 1/2) (params-with '() :ratio 1/2)))
  (is (equal '(:ratio 1/2 :side :left) (params-with '(:side :left) :ratio 1/2))))

(test params-with-replaces-an-existing-key-once
  (let ((params (params-with '(:ratio 1/2 :side :left) :ratio 3/4)))
    (is (eql 3/4 (getf params :ratio)))
    (is (eq :left (getf params :side)))
    (is (= 4 (length params)))))

(test params-with-the-current-value-returns-its-input
  (let ((params (list :side :left :ratio 1/2)))
    (is (eq params (params-with params :ratio 1/2)))
    (is (not (eq params (params-with params :ratio 3/4))))
    ;; a key present with nil differs from an absent key
    (is (not (eq params (params-with params :absent nil))))))


;;; mru-raise

(test mru-raise-moves-an-item-to-the-front-once
  (is (equal '(c a b) (mru-raise '(a b c) 'c)))
  (is (equal '(n a b) (mru-raise '(a b) 'n)) "an absent item is added first")
  (is (equal '(n) (mru-raise '() 'n))))

(test mru-raise-always-returns-a-new-list
  (let* ((list (list 'a 'b))
         (raised (mru-raise list 'a)))
    (is (equal '(a b) raised))
    (is (not (eq list raised)) "raising the first item returned the argument")))

;;; tidy-sequence

(defun tidy (sequence &rest keep)
  "TIDY-SEQUENCE over SEQUENCE, keeping KEEP though blank, where the blank items are the
symbols named BLANK*, as a list (kept new-needed)."
  (multiple-value-bind (kept new-needed)
      (tidy-sequence sequence keep
                     (lambda (item) (eql 0 (search "BLANK" (symbol-name item)))))
    (list kept new-needed)))

(test tidy-sequence-keeps-a-blank-last-item
  (is (equal '((a blank) nil) (tidy '(a blank) 'a))))

(test tidy-sequence-removes-a-blank-middle-item
  (is (equal '((a b) t) (tidy '(a blank b) 'a))))

(test tidy-sequence-keeps-a-blank-current-item
  (is (equal '((a blank b) t) (tidy '(a blank b) 'blank))))

(test tidy-sequence-keeps-each-of-several-blank-items-it-is-told-to
  (is (equal '((blank1 blank2 a) t) (tidy '(blank1 blank3 blank2 a) 'blank1 'blank2))))

(test tidy-sequence-asks-for-a-new-item-unless-the-last-is-blank
  (is (equal '((a b) t) (tidy '(a b) 'a)))
  (is (equal '((a blank) nil) (tidy '(a blank) 'a))))

(test tidy-sequence-asks-for-an-item-for-the-empty-sequence
  (is (equal '(nil t) (tidy '() nil))))
