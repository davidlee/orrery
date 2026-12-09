;;;; RFC-004 T9 audit (IDE-027): the move and split cases, run against the model.
;;;; Evidence, not a test: nothing asserts. Run from the repo root:
;;;;   CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --load .doctrine/rfc/004/rfc-004-audit-cases.lisp
;;;; Output of 2026-12-09 is quoted in rfc-004-tensions.md, section T9.
(require :asdf)
(handler-bind ((warning #'muffle-warning)) (asdf:load-system "orrery"))
(in-package :orrery.model)
(defun shape (tree)
  (if (container-p tree)
      (cons (container-rule tree) (mapcar (lambda (c) (shape (child-item c))) (container-children tree)))
      tree))
(defun tr (rule &rest items) (container rule :children (mapcar #'child items)))
(defmacro try (label tree window side)
  `(let* ((tree ,tree) (new (tree-move tree ,window ,side)))
     (format t "~&~A~%  ~S --~A ~A--> ~:[~S~;UNCHANGED (eq)~]~%" ,label (shape tree) ,window ,side (eq new tree) (shape new))))
(try "1a share-h root, window at right end, move right (along axis)" (tr 'share-h :a :b :w) :w :right)
(try "1b share-h root, move up (across axis): wrap" (tr 'share-h :a :w) :w :top)
(try "1c lone window, move up" (tr 'share-h :w) :w :top)
(try "1d master-stack root (no axis), stack window moves outward" (tr 'master-stack :m :w) :w :right)
(try "1e tabbed root (no axis)" (tr 'tabbed :a :w) :w :left)
(try "1f run-h root (root-only), move up" (tr 'run-h :a :w) :w :top)
(try "1g nested: share-v in share-h, inner window moves right at root's right end" (tr 'share-h :a (tr 'share-v :b :w)) :w :right)
(try "1h window absent" (tr 'share-h :a :b) :zz :left)
(try "2a step into a sibling container (no capacity anywhere)" (tr 'share-h :w (tr 'tabbed :a :b :c :d :e)) :w :right)
(try "2b master-stack column end hop" (container 'master-stack :children (mapcar #'child '(:m :a :b :c))) :c :bottom)
(format t "~&6 split at a boundary: insert :beside :w :top in share-h~%  ~S~%"
        (shape (tree-insert (tr 'share-h :a :w) :new '(:beside :w :top))))
(format t "~&6b same, target directly in tabbed root~%  ~S~%"
        (shape (tree-insert (tr 'tabbed :a :w) :new '(:beside :w :left))))
(format t "~&6c hint on a non-anchor lapses: ~S~%" (policy-position :last :a (hint :w :top)))
(try "1i tabbed root (no axis), move up" (tr 'tabbed :a :w) :w :top)
(try "1j overlay root (no axis), move left" (tr 'overlay :a :w) :w :left)
