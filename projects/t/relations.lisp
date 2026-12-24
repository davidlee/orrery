;;;; Direct, mutual relations between declared projects.

(in-package #:orrery.projects/tests)
(in-suite :projects)

(defun neighbours (id &rest declarations)
  (related-project-ids id (apply #'declared declarations)))

(test relations-are-mutual-and-not-transitive
  (let ((chain '(("a" :related ("b")) ("b") ("c" :related ("b")))))
    (is (equal '("b") (apply #'neighbours "a" chain)))
    (is (equal '("a" "c") (apply #'neighbours "b" chain)))
    (is (equal '("b") (apply #'neighbours "c" chain)))))

(test a-pair-declared-on-both-sides-is-one-relation
  (let ((pair '(("a" :related ("b" "b")) ("b" :related ("a")))))
    (is (equal '("b") (apply #'neighbours "a" pair)))
    (is (equal '("a") (apply #'neighbours "b" pair)))))

(test neighbours-come-in-declaration-order
  (let ((snapshot (declared '("hub" :related ("z" "a")) '("a") '("z"))))
    (is (equal '("a" "z") (related-project-ids "hub" snapshot)))
    (is (equal '("a" "z") (ids (related-projects "hub" snapshot))))))

(test an-inactive-neighbour-is-related
  (is (equal '("off") (neighbours "on" '("on" :related ("off")) '("off" :active nil)))))

(test an-unknown-id-has-no-project-and-no-neighbours
  (let ((snapshot (declared '("a"))))
    (is (null (find-project "A" snapshot)))
    (is (null (related-projects "nobody" snapshot)))
    (is (null (related-project-ids "nobody" snapshot)))))

(test a-relation-to-self-or-to-nothing-declared-signals
  (signals declaration-error (declared '("a" :related ("nobody"))))
  (loop for declarations in '((("a") ("b" :related ("b")))
                              (("a") ("b" :related ("a" "nobody"))))
        for condition = (apply #'refusal declarations)
        do (is (equal '("b" :related)
                      (and condition
                           (list (declaration-error-record condition)
                                 (declaration-error-field condition)))))))
