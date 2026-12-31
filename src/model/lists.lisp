(in-package #:orrery.model)

;;;; List helpers: the generic list operations the tree, the edge moves, the
;;;; commands and the most-recently-used lists share. Nothing here knows about
;;;; trees.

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

(defun items-without (list others)
  "The elements of LIST, in its order, that OTHERS does not hold."
  (remove-if (lambda (item) (member item others :test #'eq)) list))

(defun also-in (items others &key (key #'identity) (test #'equal))
  "The items of ITEMS whose KEY is also the KEY of some item of OTHERS."
  (let ((keys (mapcar key others)))
    (remove-if-not (lambda (item)
                     (member (funcall key item) keys :test test))
                   items)))

(defun only-in (items others &key (key #'identity) (test #'equal))
  "The items of ITEMS whose KEY is not the KEY of any item of OTHERS."
  (let ((keys (mapcar key others)))
    (remove-if (lambda (item)
                 (member (funcall key item) keys :test test))
               items)))

(defun cycle-after (list item)
  "The element of LIST after ITEM, wrapping; the first when ITEM is not in LIST."
  (or (neighbour list item :next :wrap t) (first list)))

(defun swap-members (list a b)
  "LIST with the elements A and B exchanged."
  (mapcar (lambda (x) (cond ((eq x a) b) ((eq x b) a) (t x))) list))

(defun insert-nth (list item index)
  "LIST with ITEM inserted, to stand at INDEX."
  (append (subseq list 0 index) (cons item (nthcdr index list))))

(defun same-members-p (a b)
  "True when lists A and B hold the same objects in the same order."
  (and (= (length a) (length b)) (every #'eq a b)))

(defun same-set-p (a b)
  "True when lists A and B hold the same objects, each once, in any order."
  (and (= (length a) (length b))
       (= (length a) (length (remove-duplicates a :test #'eq)))
       (every (lambda (x) (member x b :test #'eq)) a)))

;;; Most-recently-used lists and the sequence rules

(defun mru-raise (list item)
  "LIST with ITEM first and nowhere else: the most recently used item. Always a
new list, even when ITEM was already first; LIST itself is unchanged."
  (cons item (remove item list :test #'equal)))

(defun tidy-sequence (sequence keep blank-p)
  "Two values: the items of SEQUENCE to keep, in order, and whether a new
blank item must follow them. An item goes when BLANK-P accepts it and it is
neither last nor one of KEEP. A new one is needed unless the last kept item is
blank."
  (let ((kept (loop for (item . rest) on sequence
                    unless (and rest
                                (not (member item keep :test #'eq))
                                (funcall blank-p item))
                      collect item)))
    (values kept
            (not (and kept (funcall blank-p (first (last kept))))))))

(defun exact-value (value)
  "VALUE, a float made a rational: layout is exact."
  (if (floatp value) (rational value) value))

(defun exact-params (params)
  "A new plist of PARAMS' keys and values, each float value a rational."
  (loop for (key value) on params by #'cddr
        nconc (list key (exact-value value))))

(defun params-with (params key value)
  "The plist PARAMS with KEY set to VALUE, replacing any earlier KEY. PARAMS
itself when KEY already holds a value EQL to VALUE."
  (let ((tail (nth-value 2 (get-properties params (list key)))))
    (if (and tail (eql (second tail) value))
        params
        (list* key value (alexandria:remove-from-plist params key)))))

(defun params-over (params defaults)
  "PARAMS with every key of DEFAULTS that PARAMS lacks: PARAMS wins key by key,
and the result keeps PARAMS' own key order."
  (append params
          (loop for tail on defaults by #'cddr
                for key = (first tail)
                unless (loop for (own nil) on params by #'cddr
                             thereis (eq own key))
                  append (list key (second tail)))))
