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

