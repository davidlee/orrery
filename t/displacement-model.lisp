;;;; What a cell holds, away on another display's cell and back: on trees alone, with
;;;; monitors named by keywords. See SL-058's design § Displacing a cell and § Taking
;;;; windows back.

(in-package #:orrery/tests)

(def-suite* displacement-model :in :unit)

;;; Contents as data

(defun contents-of (tree &key floating guests)
  "The contents of a cell with the tree of the literal TREE, its containers without ids,
the floats of FLOATING, as for BOXED-FLOATING-LIST, and a guest for each of GUESTS,
\(LEAF ID ...)."
  (contents (tree-of tree)
            (boxed-floating-list floating)
            (loop for (leaf . ids) in guests collect (guest leaf ids))))

(defun guest-forms (contents)
  "The guests of CONTENTS as CONTENTS-OF takes them."
  (loop for guest in (contents-guests contents)
        collect (cons (guest-leaf guest) (guest-owed-to guest))))

(defun held-form (contents)
  "What CONTENTS holds and owes, as a cell of the design's worked table says it: each leaf,
tiles first, or (LEAF ID ...) for one with a guest."
  (loop for leaf in (orrery.model::contents-leaves contents)
        collect (or (assoc leaf (guest-forms contents) :test #'same-leaf-p) leaf)))

(defun stored-contents (contents mint)
  "CONTENTS as a cell with the minter MINT stores them: each float settled, each
container with an id."
  (contents (stamp-ids (contents-tree contents) mint)
            (loop for entry in (contents-floating contents)
                  for settled = (settled-entry entry)
                  when settled collect (stamp-child settled mint))
            (contents-guests contents)))

;;; Displays that come and go. SETTLE is the least a window manager does around the two
;;; functions.

(defstruct (stand (:constructor stand (id contents)))
  "A display with one cell: its ID and CONTENTS, and while it is away the DISPLACEMENT of
the cell and the id of its HOST."
  id contents displacement host)

(defparameter *stand-mint* (counting-minter)
  "Mints the ids of the containers of every stand.")

(defun stands (&rest arguments)
  "A stand for each id and contents of ARGUMENTS, a plist, stored as a cell stores them."
  (loop for (id contents) on arguments by #'cddr
        collect (stand id (stored-contents contents *stand-mint*))))

(defun stand-of (stands id)
  (find id stands :key #'stand-id))

(defun hosts-of (stands id)
  "The ids of the hosts from the stand of ID to the one that has what it had, that first.
It goes by the hosts alone: when two return at once, one may be connected and have none of
its leaves back yet."
  (loop for host = (stand-host (stand-of stands id)) then (stand-host (stand-of stands host))
        while host
        collect host into hosts
        finally (return (reverse hosts))))

(defun send-away (stands id host-id)
  "Displace the stand of ID onto that of HOST-ID."
  (let* ((stand (stand-of stands id))
         (host (stand-of stands host-id))
         (going (stand-contents stand)))
    (setf (stand-contents host)
          (stored-contents (displace going id (stand-contents host) host-id) *stand-mint*)
          (stand-displacement stand)
          (displacement (contents-tree going) (contents-floating going))
          (stand-contents stand)
          (contents (orrery.model::replace-children (contents-tree going) '()) '())
          (stand-host stand) host-id)))

(defun bring-back (stands id)
  "Give the stand of ID back what is owed to it."
  (let* ((stand (stand-of stands id))
         (host (stand-of stands (first (hosts-of stands id))))
         (standing (loop for other in stands
                         for other-id = (stand-id other)
                         when (member id (cons other-id (hosts-of stands other-id)))
                           collect other-id)))
    (multiple-value-bind (back left)
        (take-back (stand-displacement stand) id standing
                   (stand-contents host) (stand-id host))
      (setf (stand-contents stand) (stored-contents back *stand-mint*)
            (stand-contents host) (stored-contents left *stand-mint*)
            (stand-displacement stand) nil
            (stand-host stand) nil))))

(defun settle (stands &rest connected)
  "STANDS once the displays of the ids CONNECTED, the one used last first, are the
connected ones: each that is connected and has a host takes back what it had, then each
other without one is displaced onto the first."
  (dolist (stand stands)
    (when (and (member (stand-id stand) connected) (stand-host stand))
      (bring-back stands (stand-id stand))))
  (dolist (stand stands stands)
    (unless (or (null connected)
                (member (stand-id stand) connected)
                (stand-host stand))
      (send-away stands (stand-id stand) (first connected)))))

(defun contents-on (stands id)
  (stand-contents (stand-of stands id)))

(defun edit-on (stands id function)
  "Replace the tree and floating list of the stand of ID by the two values of FUNCTION of
them, as an edit by the user does, and keep its guests."
  (let ((contents (contents-on stands id)))
    (setf (stand-contents (stand-of stands id))
          (stored-contents (multiple-value-call #'contents
                             (funcall function (contents-tree contents)
                                      (contents-floating contents))
                             (contents-guests contents))
                           *stand-mint*))))

(defun is-held (stands &rest expected)
  "Check that each stand holds and owes what EXPECTED, a plist from id to HELD-FORM, says."
  (loop for (id form) on expected by #'cddr
        do (is (equal form (held-form (contents-on stands id))) "on ~S: ~S, not ~S"
               id (held-form (contents-on stands id)) form)))

(defun is-tree-on (expected stands id)
  (is-tree expected (contents-tree (contents-on stands id))))

;;; The worked table of the design: w on A, s on A and B, t on A and C

(defun worked-stands ()
  (stands :a (contents-of '(share-h () :w :s :t))
          :b (contents-of '(share-h () :s))
          :c (contents-of '(share-h () :t))))

(defun worked-stands-with-a-and-b-away ()
  "The WORKED-STANDS after the first events of the table, each checked."
  (let ((stands (worked-stands)))
    (is-held stands :a '(:w :s :t) :b '(:s) :c '(:t))
    ;; A unplugged, B used last
    (settle stands :b :c)
    (is-held stands :a '() :b '((:s :b :a) (:w :a) (:t :a)) :c '(:t))
    ;; B unplugged
    (settle stands :c)
    (is-held stands :a '() :b '() :c '((:t :c :a) (:s :b :a) (:w :a)))
    stands))

(defun is-as-at-first (stands)
  (is (equalp (mapcar #'held-form (mapcar #'stand-contents (worked-stands)))
              (mapcar #'held-form (mapcar #'stand-contents stands))))
  (is-tree-on '(share-h () :w :s :t) stands :a)
  (is-tree-on '(share-h () :s) stands :b)
  (is-tree-on '(share-h () :t) stands :c))

(test the-host-returns-before-the-display-whose-windows-it-has
  (let ((stands (worked-stands-with-a-and-b-away)))
    (settle stands :c :b)
    (is-held stands :a '() :b '((:s :b :a) (:w :a) (:t :a)) :c '(:t))
    (settle stands :c :b :a)
    (is-as-at-first stands)))

(test the-display-displaced-first-returns-before-its-host
  (let ((stands (worked-stands-with-a-and-b-away)))
    (settle stands :c :a)
    (is-held stands :a '(:w :s :t) :b '() :c '(:t (:s :b)))
    (settle stands :c :a :b)
    (is-as-at-first stands)))

(test two-displays-that-return-at-once-each-take-their-own-in-either-order
  (dolist (order (list #'identity #'reverse))
    (let ((stands (worked-stands-with-a-and-b-away)))
      (settle (funcall order stands) :c :b :a)
      (is-as-at-first stands))))

;;; What goes

(defun is-displaced (expected-tree going host)
  "Check that the contents GOING, displaced from :A onto HOST on :B, make EXPECTED-TREE
there; return what :B holds then."
  (let ((then (displace going :a host :b)))
    (is-tree expected-tree (contents-tree then))
    then))

(test a-displaced-strip-is-a-row-of-shares-and-comes-back-a-strip
  (let* ((strip '(run-h (:width 1/3) (:a 1 1/5) (:b 2) (share-v () :c :d)))
         (stands (stands :a (contents-of strip) :b (contents-of '(master-stack () :x))))
         (before (contents-on stands :a)))
    (settle stands :b)
    (is-tree-on '(master-stack () :x (share-h () :a (:b 2) (share-v () :c :d))) stands :b)
    (settle stands :b :a)
    (is (equalp before (contents-on stands :a)))
    (is-tree-on '(master-stack () :x) stands :b)))

(test the-group-keeps-the-rule-and-params-of-the-root-it-was
  (is-displaced '(share-h () :x (master-stack (:ratio 3/5) :a :b))
                (contents-of '(master-stack (:ratio 3/5) :a :b))
                (contents-of '(share-h () :x))))

(test no-container-that-is-displaced-keeps-its-id
  (let ((then (displace (stored-contents
                         (contents-of '(share-h () :a (share-v () :b :c))
                                      :floating `(((tabbed () :d :e) ,*float-box*)))
                         (counting-minter))
                        :a
                        (contents (stamped '(tabbed () :x) (constantly "host")) '())
                        :b)))
    (is-ids '("host" :x (nil :a (nil :b :c))) (contents-tree then))
    (is-ids '(nil :d :e) (child-item (first (contents-floating then))))))

(defparameter *strip-literal* '(run-h (:width 1/3) (:a 1 1/5) (:b 2) (share-v () :c :d))
  "A strip, whose arrangement a group below a root does not keep.")

(test what-enters-a-blank-host-enters-whole-and-the-host-is-as-it-was-after
  (let* ((stands (stands :a (contents-of *strip-literal*)
                         :b (contents-of '(run-h (:column-rule tabbed)))))
         (before (contents-on stands :b)))
    (settle stands :b)
    (is-tree-on *strip-literal* stands :b)
    (is (equal (container-id (contents-tree before))
               (container-id (contents-tree (contents-on stands :b)))))
    (settle stands :a :b)
    (is-tree-on *strip-literal* stands :a)
    (is (equalp before (contents-on stands :b)))))

(test what-goes-on-from-a-host-that-was-blank-is-arranged-as-it-was-there
  ;; :b, blank, has the strip when it goes itself: to a blank display, and to one that is not
  (loop for (host expected) in `(((tabbed ()) ,*strip-literal*)
                                 ((tabbed () :x)
                                  (tabbed () :x (share-h () :a (:b 2) (share-v () :c :d)))))
        do (let* ((stands (stands :a (contents-of *strip-literal*)
                                  :b (contents-of '(master-stack (:ratio 3/5)))
                                  :c (contents-of host)))
                  (before (mapcar #'stand-contents stands)))
             (settle stands :b :c)
             (settle stands :c)
             (is-tree-on expected stands :c)
             (settle stands :c :b)
             (is-tree-on *strip-literal* stands :b)
             (settle stands :c :b :a)
             (is (equalp before (mapcar #'stand-contents stands))))))

(test the-root-of-a-host-that-was-blank-is-its-own-again-unless-the-user-set-it
  ;; (WHAT EDIT ROOT): what the user does on the host meanwhile, and its root after, empty or
  ;; with :new, a window of its own
  (loop for (what edit root)
          in (list (list "nothing" #'identity '(tabbed ()))
                   (list "a rule"
                         (lambda (tree) (orrery.model::tree-set-rule tree :root 'share-v))
                         '(share-v ()))
                   (list "a param"
                         (lambda (tree) (orrery.model::tree-set-param tree :root :width 1/2))
                         '(run-h (:width 1/2)))
                   (list "a param set as it was"
                         (lambda (tree) (orrery.model::tree-set-param tree :root :width 1/3))
                         '(tabbed ())))
        do (dolist (own '(() (:new)))
             (let ((stands (away-stands *strip-literal* '(tabbed ()))))
               (edit-on stands :b
                        (lambda (tree floating)
                          (values (reduce (lambda (tree window) (tree-insert tree window :last))
                                          own :initial-value (funcall edit tree))
                                  floating)))
               (home-stands stands)
               (is-tree-on *strip-literal* stands :a)
               (is (equal (append root own)
                          (tree-form (contents-tree (contents-on stands :b))))
                   "~A, with ~S: ~S" what own
                   (tree-form (contents-tree (contents-on stands :b))))
               (is (null (getf (container-params (contents-tree (contents-on stands :b)))
                               :own-root)))))))

(test a-container-made-in-a-host-that-was-blank-has-nothing-of-the-hosts-own-root
  (let ((stands (away-stands *strip-literal* '(tabbed ()))))
    (is (null (getf (container-params
                     (orrery.model::run-container (contents-tree (contents-on stands :b))
                                                  '(:a :b)))
                    :own-root)))))

(test a-blank-cell-that-goes-adds-nothing
  (let* ((host (contents-of '(share-h () :x)))
         (then (displace (contents-of '(tabbed ())) :a host :b)))
    (is (eq (contents-tree host) (contents-tree then)))
    (is (equal '(:x) (held-form then)))))

(test floats-go-with-their-boxes-and-marks-after-the-hosts-and-come-back
  (let* ((box '(1/8 1/8 1/3 1/3))
         (stands (stands :a (contents-of '(share-h ())
                                         :floating `((:f ,box (:maximized :on))
                                                     ((share-h () :g :h) ,*float-box*)))
                         :b (contents-of '(share-h () :x)
                                         :floating `((:y ,*float-box*) (:g ,box)))))
         (before (contents-on stands :a)))
    (settle stands :b)
    (is-held stands :b '(:x :y (:g :b :a) (:f :a) (:h :a)))
    (let ((floating (contents-floating (contents-on stands :b))))
      (is (equal '((:y) (:g) (:f :maximized :on) (:h)) (floating-list-form floating)))
      (is (equalp (list (apply #'rect box) (apply #'rect *float-box*))
                  (mapcar #'child-box (last floating 2)))))
    (settle stands :a :b)
    (is (equalp before (contents-on stands :a)))
    (is-held stands :b '(:x :y :g))))

(test a-leaf-the-host-has-stays-where-the-host-has-it
  ;; :s is tiled in one and floats in the other
  (let ((then (is-displaced '(share-h () :x :a)
                            (contents-of '(share-h () :a :s))
                            (contents-of '(share-h () :x)
                                         :floating `((:s ,*float-box*))))))
    (is (equal '(:x (:a :a) (:s :b :a)) (held-form then)))
    (is (= 1 (length (contents-floating then))))))

(test a-tile-that-goes-alone-keeps-its-marks
  (is-displaced '(share-h () :x (:minimised :a))
                (contents-of '(share-h () (:minimised :a)))
                (contents-of '(share-h () :x))))

(test an-embed-goes-and-comes-back-as-a-window-does
  (let* ((stands (stands :a (contents-of `(share-h () ,(embed "web" "m")))
                         :b (contents-of '(share-h () :x))))
         (before (contents-on stands :a)))
    (settle stands :b)
    (is (= 1 (length (tree-embeds (contents-tree (contents-on stands :b))))))
    (is (equal '((:a)) (mapcar #'guest-owed-to (contents-guests (contents-on stands :b)))))
    (settle stands :a :b)
    (is (equalp before (contents-on stands :a)))
    (is-tree-on '(share-h () :x) stands :b)))

(test embeds-of-one-home-are-one-leaf-and-of-two-are-two
  (flet ((with-embed (monitor-id) (contents-of `(share-h () ,(embed "web" monitor-id)))))
    (let* ((stands (stands :a (with-embed "m") :b (with-embed "m") :c (with-embed "n")))
           (own (first (tree-embeds (contents-tree (contents-on stands :b))))))
      (settle stands :b :c)
      (is (equal '((:b :a))
                 (mapcar #'guest-owed-to (contents-guests (contents-on stands :b)))))
      (settle stands :b)
      (is (equal (list own) (remove "n" (tree-embeds (contents-tree (contents-on stands :b)))
                                    :key #'embed-monitor-id :test #'equal))
          "the host keeps its own")
      (is (equal '((:b :a) (:c))
                 (mapcar #'guest-owed-to (contents-guests (contents-on stands :b)))))
      (settle stands :a :b :c)
      (dolist (stand stands)
        (is (= 1 (length (tree-embeds (contents-tree (stand-contents stand))))))
        (is (null (contents-guests (stand-contents stand))))))))

(test a-leaf-that-goes-to-the-only-monitor-it-is-owed-to-is-no-guest
  (is (equal '(:x :a (:b :b :c))
             (held-form (displace (contents-of '(share-h () :a :b)
                                               :guests '((:a :b) (:b :b :c)))
                                  :a (contents-of '(share-h () :x)) :b)))))

(test a-guest-whose-leaf-has-left-goes-nowhere-and-says-nothing
  ;; :a left the cell that goes, and :b, which goes, had left the host
  (is (equal '(:x (:b :a))
             (held-form (displace (contents-of '(share-h () :b) :guests '((:a :c)))
                                  :a
                                  (contents-of '(share-h () :x) :guests '((:b :d)))
                                  :b))))
  (is (equal '((:b :a))
             (guest-forms (displace (contents-of '(share-h () :b) :guests '((:a :c)))
                                    :a
                                    (contents-of '(share-h () :x) :guests '((:x-gone :d)))
                                    :b)))))

;;; What comes back

(defun away-stands (tree &optional (host '(share-h () :x)))
  "Two stands, :A of the literal TREE, away on :B, of the literal HOST."
  (settle (stands :a (contents-of tree) :b (contents-of host)) :b))

(defun home-stands (stands)
  "STANDS, as for AWAY-STANDS, once :A has returned."
  (settle stands :a :b))

(test a-leaf-owed-to-two-returns-to-one-and-stays-for-the-other
  (multiple-value-bind (back left)
      (take-back (displacement (tree-of '(share-h () :s)) '()) :b '(:b)
                 (contents-of '(share-h () :x :s) :guests '((:s :b :a))) :c)
    (is (equal '(:s) (held-form back)))
    (is (equal '(:x (:s :a)) (held-form left)))))

(test a-window-that-left-the-host-leaves-a-gap-that-closes
  (let ((stands (away-stands '(share-h () (:a 2) (share-v () :b :c) (:d 3)))))
    (edit-on stands :b (lambda (tree floating) (without-windows tree floating '(:b :d))))
    (home-stands stands)
    (is-tree-on '(share-h () (:a 2) :c) stands :a)
    (is-held stands :a '(:a :c) :b '(:x))))

(test a-window-the-user-moved-in-the-host-goes-home-from-there
  (let ((stands (away-stands '(share-h () :a :b :c)))
        (box (apply #'rect *float-box*)))
    (edit-on stands :b (lambda (tree floating) (floated tree floating :a box)))
    (edit-on stands :b (lambda (tree floating)
                         (values (tree-insert (tree-remove-windows tree '(:b)) :b :first)
                                 floating)))
    (is-held stands :b '((:b :a) :x (:c :a) (:a :a)))
    (home-stands stands)
    (is-tree-on '(share-h () :a :b :c) stands :a)
    (is-held stands :a '(:a :b :c) :b '(:x))))

(test a-window-the-user-added-to-the-group-stays
  (let ((stands (away-stands '(share-v () :a :b))))
    (edit-on stands :b (lambda (tree floating)
                         (values (tree-insert tree :new '(:after :a)) floating)))
    (is-tree-on '(share-h () :x (share-v () :a :new :b)) stands :b)
    (home-stands stands)
    (is-tree-on '(share-h () :x :new) stands :b)
    (is-held stands :a '(:a :b) :b '(:x :new))))

(test a-leaf-the-displacement-lacks-stays-in-the-host
  (multiple-value-bind (back left)
      (take-back (displacement (tree-of '(share-h () :a)) '()) :a '(:a)
                 (contents-of '(share-h () :a :b) :guests '((:a :a) (:b :a))) :b)
    (is (equal '(:a) (held-form back)))
    (is (equal '((:b :a)) (held-form left)))))

;;; The marks a leaf comes back with: the ones it has on the host, where the newer act is

(defun marks-on (stands id leaf)
  "The marks of LEAF's occurrence on the stand of ID."
  (let ((contents (contents-on stands id)))
    (occurrence-marks (contents-tree contents) (contents-floating contents) leaf)))

(defun shutting (tree floating item)
  "TREE and FLOATING with the occurrence of ITEM marked minimised, as the user does it."
  (with-occurrence-marks tree floating item (lambda (marks) (with-mark marks :minimised :on))))

(defun shutting-around (tree floating leaf)
  "TREE and FLOATING with the innermost container that holds LEAF marked minimised."
  (shutting tree floating (second (lineage (holding-tree tree floating leaf) leaf))))

(defparameter *some-marks*
  '(() (:minimised :on) (:fullscreen :on) (:maximized :on) (:fullscreen :off :minimised :on))
  "Marks an occurrence may have: each key, and two at once.")

(test a-leaf-that-goes-home-has-the-marks-it-has-on-the-host-and-its-old-place
  (let ((embed (embed "web" "m")))
    (alexandria:map-product
     (lambda (saved now)
       (let ((stands (stands :a (contents-of `(share-h () :u (,embed 3) (share-v () :v (:t 2)))
                                             :floating `((:f (1/8 1/8 1/3 1/3) ,saved)))
                             :b (contents-of '(share-h () :x)))))
         (flet ((mark (id marks &rest leaves)
                  (dolist (leaf leaves)
                    (edit-on stands id (lambda (tree floating)
                                         (with-occurrence-marks tree floating leaf
                                                                (constantly marks)))))))
           (mark :a saved :t embed)
           (let ((before (contents-on stands :a)))
             (settle stands :b)
             (mark :b now :t embed :f)
             (settle stands :a :b)
             (dolist (leaf (list :t embed :f))
               (is-marks now (marks-on stands :a leaf)))
             (is (null (marks-on stands :a :u)))
             ;; its place: once marked as before, all is as before
             (mark :a saved :t embed :f)
             (is (equalp before (contents-on stands :a)))))))
     *some-marks* *some-marks*)))

(test a-leaf-has-its-marks-at-home-also-when-the-user-moved-it-between-tiles-and-floats
  (let ((stands (stands :a (contents-of '(share-h () :t :u) :floating `((:f ,*float-box*)))
                        :b (contents-of '(share-h () :x)))))
    (settle stands :b)
    (edit-on stands :b (lambda (tree floating)
                         (floated tree floating :t (apply #'rect *float-box*))))
    (edit-on stands :b (lambda (tree floating) (unfloated tree floating :f :last)))
    (dolist (leaf '(:t :f))
      (edit-on stands :b (lambda (tree floating) (shutting tree floating leaf))))
    (settle stands :a :b)
    (is-tree-on '(share-h () (:minimised :t) :u) stands :a)
    (is (equal '((:f :minimised :on))
               (floating-list-form (contents-floating (contents-on stands :a)))))))

(test an-embed-read-from-a-file-has-its-marks-at-home-too
  ;; the displacement and the host have each an object of their own for it
  (flet ((embed-in (marks)
           `((,(embed "web" "m") ,*float-box* ,marks))))
    (dolist (now *some-marks*)
      (let ((back (take-back (displacement (tree-of '(share-h () :u))
                                           (boxed-floating-list (embed-in '())))
                             :a '(:a)
                             (contents-of '(share-h () :x :u)
                                          :floating (embed-in now)
                                          :guests `((:u :a) (,(embed "web" "m") :a)))
                             :b)))
        (is-marks now (child-marks (first (contents-floating back))))))))

(test a-leaf-that-returns-and-stays-too-has-the-marks-it-had-on-each
  (alexandria:map-product
   (lambda (saved own)
     (let ((stands (stands :a (contents-of '(share-h () :u) :floating `((:s ,*float-box* ,saved)))
                           :b (contents-of '(share-h () :x)
                                           :floating `((:s ,*float-box* ,own))))))
       (settle stands :b)
       (is-marks own (marks-on stands :b :s))
       (settle stands :a :b)
       (is-marks saved (marks-on stands :a :s))
       (is-marks own (marks-on stands :b :s))))
   *some-marks* *some-marks*))

(test a-container-comes-back-minimised-only-when-no-window-it-hides-was-in-view
  (loop for (what saved edits home) in
        `(("nothing was done"
           (share-h () :u (:minimised (share-v () :a (:minimised :b)))) ()
           (share-h () :u (:minimised (share-v () :a (:minimised :b)))))
          ("a window was restored: the other comes in view with it"
           (share-h () :u (:minimised (share-v () :a :b))) ((unsuppressing :a))
           (share-h () :u (share-v () :a :b)))
          ("and one with a mark of its own stays minimised"
           (share-h () :u (:minimised (share-v () :a (:minimised :b)))) ((unsuppressing :a))
           (share-h () :u (share-v () :a (:minimised :b))))
          ("the inner of two stays when only what is beside it was restored"
           (share-h () :u (:minimised (share-v () :a (:minimised (tabbed () :b :c)))))
           ((unsuppressing :a))
           (share-h () :u (share-v () :a (:minimised (tabbed () :b :c)))))
          ("both go when what is in the inner was"
           (share-h () :u (:minimised (share-v () :a (:minimised (tabbed () :b :c)))))
           ((unsuppressing :b))
           (share-h () :u (share-v () :a (tabbed () :b :c))))
          ("restored, and one of its windows minimised again"
           (share-h () :u (:minimised (share-v () :a :b))) ((unsuppressing :a) (shutting :b))
           (share-h () :u (share-v () :a (:minimised :b))))
          ("the user minimised the display's group"
           (share-h () (:u 2) (share-v () :a :b)) ((shutting-around :u))
           (share-h () ((:minimised :u) 2) (share-v () (:minimised :a) (:minimised :b))))
          ("the user minimised a container of it"
           (share-h () :u (share-v () :a :b)) ((shutting-around :a))
           (share-h () :u (share-v () (:minimised :a) (:minimised :b))))
          ("the user minimised the group round one that was minimised"
           (share-h () :u (:minimised (share-v () :a :b))) ((shutting-around :u))
           (share-h () (:minimised :u) (:minimised (share-v () :a :b))))
          ("what it hides has become one window there, which has its mark"
           (share-h () :u (:minimised (share-v () :a :s))) ()
           (share-h () :u (:minimised (share-v () :a :s))))
          ("and that one was restored"
           (share-h () :u (:minimised (share-v () :a :s))) ((unsuppressing :a))
           (share-h () :u (share-v () :a :s)))
          ("a window in view on the host that stays there opens nothing"
           (share-h () :u (:minimised :s)) ()
           (share-h () :u (:minimised :s))))
        do (let ((stands (away-stands saved '(share-h () :x :s))))
             (loop for (edit leaf) in edits
                   do (edit-on stands :b (lambda (tree floating)
                                           (funcall edit tree floating leaf))))
             (home-stands stands)
             (is (equal home (tree-form (contents-tree (contents-on stands :a))))
                 "~A: ~S" what (tree-form (contents-tree (contents-on stands :a))))
             (is-tree-on '(share-h () :x :s) stands :b))))

(test a-floating-container-comes-back-minimised-by-the-same-rule
  (loop for (marks edits expected inside) in
        '(((:minimised :on) () (:minimised :on) (tabbed () :a :b))
          ((:minimised :on) ((unsuppressing :a)) () (tabbed () :a :b))
          (() ((shutting-around :a)) () (tabbed () (:minimised :a) (:minimised :b))))
        do (let ((stands (stands :a (contents-of '(share-h ())
                                                 :floating `(((tabbed () :a :b) ,*float-box*
                                                              ,marks)))
                                 :b (contents-of '(share-h () :x)))))
             (settle stands :b)
             (loop for (edit leaf) in edits
                   do (edit-on stands :b (lambda (tree floating)
                                           (funcall edit tree floating leaf))))
             (home-stands stands)
             (let ((entry (first (contents-floating (contents-on stands :a)))))
               (is-marks expected (child-marks entry))
               (is-tree inside (child-item entry))))))

(test the-marks-a-window-has-on-one-host-go-with-it-to-the-next
  (let ((stands (stands :a (contents-of '(share-h () :u (:minimised :w)))
                        :b (contents-of '(share-h () :x))
                        :c (contents-of '(share-h () :y)))))
    (settle stands :b :c)
    (edit-on stands :b (lambda (tree floating) (unsuppressing tree floating :w)))
    (edit-on stands :b (lambda (tree floating) (shutting tree floating :u)))
    (settle stands :c)
    (settle stands :a :c)
    (is-tree-on '(share-h () (:minimised :u) :w) stands :a)))

;;; Any order

(defun random-contents ()
  "Contents of a random tree, a strip at times, with floats, plain and of two windows, and
at times an embed. Windows are small integers, so two cells share some."
  (let* ((form (funcall (gen-tree-literal :max-depth 2 :max-children 3
                                          :root-rule (when (chance-p 3) 'run-h))))
         (tree (normalise (tree-of form)))
         (others (alexandria:shuffle
                  (set-difference '(0 1 2 3 4 5 6 7) (tree-windows tree)))))
    (contents (if (chance-p 3) (tree-insert tree (embed "web" "m") :last) tree)
              (boxed-floating-list
               (loop for item in (list (first others)
                                       (when (nthcdr 2 others)
                                         `(tabbed () ,(second others) ,(third others))))
                     when (and item (chance-p 2))
                       collect (list item *float-box*))))))

(defun lost-or-doubled (stands connected leaves)
  "What is wrong with STANDS, of which CONNECTED are connected, that began with LEAVES, a
list from id to leaves: a list of strings, NIL when nothing is."
  (flet ((leaves-on (id) (orrery.model::contents-leaves (contents-on stands id))))
    (loop for (id . own) in leaves
          for held = (leaves-on id)
          for where = (if (stand-host (stand-of stands id)) (first (hosts-of stands id)) id)
          unless (subsetp own (leaves-on where) :test #'same-leaf-p)
            collect (format nil "~S lost a leaf" id)
          unless (= (length held) (length (remove-duplicates held :test #'same-leaf-p)))
            collect (format nil "~S holds a leaf twice" id)
          when (and connected (not (member id connected)) held)
            collect (format nil "~S is away and holds a leaf" id))))

(test displays-that-go-and-return-in-any-order-end-as-they-began
  (with-fixed-random-state
    (for-all ((contents (lambda () (loop repeat 4 collect (random-contents))))
              (events (lambda ()
                        (loop repeat (random-between 1 8)
                              collect (remove-if (lambda (id) (declare (ignore id)) (chance-p 2))
                                                 (alexandria:shuffle (list :a :b :c :d)))))))
      (let* ((stands (apply #'stands (mapcan #'list (list :a :b :c :d) contents)))
             (before (mapcar #'stand-contents stands))
             (leaves (loop for stand in stands
                           collect (cons (stand-id stand)
                                         (orrery.model::contents-leaves
                                          (stand-contents stand))))))
        (dolist (connected events)
          (apply #'settle (alexandria:shuffle (copy-list stands)) connected)
          (is (null (lost-or-doubled stands connected leaves))))
        (settle (alexandria:shuffle (copy-list stands)) :a :b :c :d)
        (is (equalp before (mapcar #'stand-contents stands)))
        (is (every #'null (mapcar #'stand-displacement stands)))))))

;;; What the WM asks before and after

(test guests-that-owe-nothing-go
  (flet ((settled (&rest guests)
           (settled-guests (contents (tree-of '(share-h () :p :q)) '() guests) :here
                           (lambda (id) (eq id :away))))
         (form (guests)
           (mapcar (lambda (guest) (cons (guest-leaf guest) (guest-owed-to guest))) guests)))
    (loop for (owed expected) in '(((:away) ((:p :away)))
                                   ((:here :away) ((:p :here :away)))
                                   ((:gone :away) ((:p :away)))
                                   ((:here) ())
                                   ((:gone) ()))
          do (is (equal expected (form (settled (guest :p owed)))) "~S" owed))
    (is (null (settled (guest :elsewhere '(:away)))) "a leaf the cell does not hold")
    (let ((guests (list (guest :p '(:away)) (guest :q '(:here :away)))))
      (is (eq guests (settled-guests (contents (tree-of '(share-h () :p :q)) '() guests) :here
                                     (lambda (id) (eq id :away))))))))
