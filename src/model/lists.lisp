(in-package #:orrery.model)

;;;; List helpers: the generic list operations the tree, the edge moves and the
;;;; commands share. Nothing here knows about trees.

(defun neighbour (list item direction &key wrap)
  "The element of LIST after (DIRECTION :next) or before (:previous) ITEM, or
nil: at an end, unless WRAP goes round; when ITEM is not in LIST."
  (let ((i (position item list :test #'eq))
        (n (length list)))
    (when i
      (let ((j (ecase direction (:next (1+ i)) (:previous (1- i)))))
        (if wrap
            (nth (mod j n) list)
            (and (< -1 j n) (nth j list)))))))

(defun swap-members (list a b)
  "LIST with the elements A and B exchanged."
  (mapcar (lambda (x) (cond ((eq x a) b) ((eq x b) a) (t x))) list))

(defun same-members-p (a b)
  "True when lists A and B hold the same objects in the same order."
  (and (= (length a) (length b)) (every #'eq a b)))

(defun params-with (params key value)
  "The plist PARAMS with KEY set to VALUE, replacing any earlier KEY. PARAMS
itself when KEY already holds a value EQL to VALUE."
  (let ((tail (nth-value 2 (get-properties params (list key)))))
    (if (and tail (eql (second tail) value))
        params
        (list* key value (alexandria:remove-from-plist params key)))))
