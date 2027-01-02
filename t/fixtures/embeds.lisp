;;;; A WM whose current context shows another in an embed (SL-043).

(in-package #:orrery/tests)

(defun place-embed (wm context)
  "Put an embed of CONTEXT last in the root of the current cell of WM; return it."
  (let ((leaf (embed-of wm context)))
    (tile-last (presented-cell wm) leaf)
    leaf))

(defun host-wm (&key (tree '(share-h () a b)) (home '(tabbed () x y)) (focus '(b a))
                     home-focus contexts)
  "A WM of 800 by 600 whose current context tiles TREE and an embed of the context
\"home\", which tiles HOME. FOCUS and HOME-FOCUS are the focus orders of the two."
  (let ((wm (wm-with-output
             (make-test-wm :tree tree :focus focus
                           :contexts (cons (list :tree home :name "home" :focus home-focus)
                                           contexts))
             :out 800 600)))
    (place-embed wm (find-context wm "home"))
    wm))

(defun drawn-host-wm (&key (tree '(share-h () a b)) (home '(tabbed () x y)) (focus '(b a))
                           second)
  "A HOST-WM of adopted windows named in TREE and HOME, its plan stored and drawn when
run under WITH-DRAG-SESSION. With SECOND, a further embed, last, shows a context of that
name, which tiles SECOND."
  (let* ((windows (windows-by-name 'a 'b 'x 'y 'z))
         (wm (host-wm :tree (sublis windows tree) :home (sublis windows home)
                      :focus (sublis windows focus)
                      :contexts (and second
                                     `((:tree ,(sublis windows second) :name "second"))))))
    (apply #'register-windows wm (mapcar #'cdr windows))
    (when second (place-embed wm (find-context wm "second")))
    (let ((*wm* wm))
      (manage-sent wm)
      (rendered wm))
    wm))

(defun home-cell (wm &optional (name "home"))
  (cell-of wm name))

(defun embed-in-run (wm)
  "WM, a HOST-WM with the focus on the tile before its embed, with a run of the two
selected."
  (run-command wm #'start-span)
  (run-command wm #'span-forward)
  wm)
