;;;; The restart-state codec, text half (SL-017 PHASE-01): attribute records,
;;;; encoding a snapshot, the header, and decoding a body with every check.
;;;; Pure: text lives in string streams. Bodies are literals (see
;;;; t/fixtures/restart-state.lisp); a malformed shape is a one-field
;;;; perturbation of a valid one, so what makes it a problem is the
;;;; perturbation and nothing else.

(in-package #:orrery/tests)

(def-suite* restart-state :in :unit)

;;; Helpers local to this file

(defun is-problem (description body)
  "Check that decoding the BODY literal gives no state and a problem string."
  (multiple-value-bind (saved problem) (decode-body body)
    (is (null saved) "~A: the file decoded" description)
    (is (stringp problem) "~A: no problem string, got ~S" description problem)))

(defun is-text-problem (description text)
  "Check that decoding TEXT, header and body, gives no state and a problem."
  (multiple-value-bind (saved problem) (decode-restart-text text)
    (is (null saved) "~A: the file decoded" description)
    (is (stringp problem) "~A: no problem string, got ~S" description problem)))

(defmacro are-problems (&body cases)
  "Each of CASES, (DESCRIPTION BODY-FORM), is a body that must be a problem."
  `(progn ,@(loop for (description body) in cases
                  collect `(is-problem ,description ,body))))

(defun in-context (&rest overrides)
  "A body whose only context is the default one with OVERRIDES."
  (body-literal :contexts (list (apply #'context-literal overrides))))

(defun other-context (&rest overrides)
  "A second valid context, sharing nothing with the default one but its window."
  (apply #'context-literal
         (append overrides
                 (list :id "b8r5y3z" :ordinal 2
                       :tree (saved-tree-literal :id "m2k7j4g")))))

(defun plus-window (&rest overrides)
  "A body with the default window and a second one, which no tree holds, with
OVERRIDES: only the window checks can fail it."
  (body-literal
   :windows (list (window-literal)
                  (apply #'window-literal
                         (append overrides
                                 (list :identifier "0f9e8d7c6b5a" :id "t4v8c2m"))))))

(defun floating-window-literal (&rest overrides)
  "A second window, for a floating entry to name."
  (apply #'window-literal
         (append overrides (list :identifier "deadbeef0001" :id "t4v8c2m"))))

(defun with-floating-entries (&rest entries)
  "A body whose only context floats ENTRIES, of the window FLOATING-WINDOW-LITERAL
describes: only the checks on a floating list can fail it."
  (body-literal :contexts (list (context-literal :floating entries))
                :windows (list (window-literal) (floating-window-literal))))

(defun empty-tree-literal (id)
  "A saved container with ID, the default rule and no children."
  (saved-tree-literal :id id :children '()))

(defun saved-tree-of (saved-state)
  "The tree of the first context of SAVED-STATE."
  (only-tree (first (saved-state-contexts saved-state))))

(defun note-mentions-p (name notes)
  "True when one of NOTES, strings, names NAME, in any case."
  (some (lambda (note) (search name note :test #'char-equal)) notes))

(defun long-string (length)
  "A string of LENGTH characters, a valid attribute value when short enough."
  (make-string length :initial-element #\x))

;;; Attribute records

(test an-attribute-record-as-a-window-holds-it-is-accepted
  ;; rejects: a predicate that wants the wire form (vectors) or refuses a
  ;; list value, or one that refuses the empty record every window starts with
  (is (attribute-record-p '()))
  (is (attribute-record-p '(("role" . "scratch"))))
  (is (attribute-record-p '(("role" . "scratch") ("tags" "a" "b"))))
  (is (attribute-record-p '(("tags" "only")))))

(test an-attribute-record-outside-the-grammar-is-refused
  ;; rejects: checking values but not keys, keys but not duplicates, or the
  ;; empty list that a record never holds (nil is the deletion marker)
  (is-false (attribute-record-p '(("bad key" . "x"))) "a key with a space")
  (is-false (attribute-record-p '(("" . "x"))) "an empty key")
  (is-false (attribute-record-p '((:role . "x"))) "a key that is not a string")
  (is-false (attribute-record-p '(("a" . "1") ("a" . "2"))) "a duplicate key")
  (is-false (attribute-record-p '(("a"))) "an empty list value")
  (is-false (attribute-record-p '(("a" . 1))) "a number value")
  (is-false (attribute-record-p '(("a" 1 2))) "a list of numbers")
  (is-false (attribute-record-p '("a")) "not an alist")
  (is-false (attribute-record-p "a") "not a list"))

(test an-attribute-record-over-the-length-bounds-is-refused
  (let ((over (long-string (1+ +max-attribute-value-length+))))
    (is-false (attribute-record-p (list (cons "a" over))) "an over-long string")
    (is-false (attribute-record-p (list (list "a" "fine" over)))
              "an over-long string in a list"))
  (is-false (attribute-record-p
             (list (cons "a" (loop repeat (1+ +max-attribute-array-length+)
                                   collect "x"))))
            "a list over the array bound"))

(test an-attribute-record-over-the-record-bounds-is-refused
  ;; each part is within its bound; the whole is not
  (is-false (attribute-record-p
             (loop for index below (1+ +max-attribute-keys+)
                   collect (cons (format nil "k~D" index) "v")))
            "too many keys")
  (let ((record (loop for index below +max-attribute-keys+
                      collect (cons (format nil "k~D" index)
                                    (long-string +max-attribute-value-length+)))))
    (is (every (lambda (entry)
                 (attribute-record-p (list entry)))
               record)
        "each entry alone is within bounds")
    (is-false (attribute-record-p record) "too many bytes")))

(test attribute-value-p-still-takes-the-wire-form
  ;; the wire form is a string or a vector of strings; restating it over
  ;; shared checks must not widen it to a record's list
  (is (attribute-value-p "x"))
  (is (attribute-value-p #("a" "b")))
  (is-false (attribute-value-p '("a")) "a list is a record's, not the wire's")
  (is-false (attribute-value-p 5))
  (is-false (attribute-value-p "") "an empty string")
  (is-false (attribute-value-p #()) "an empty vector")
  (is-false (attribute-value-p #(1)) "a vector of numbers")
  (is-false (attribute-value-p (long-string (1+ +max-attribute-value-length+)))
            "an over-long string"))

;;; The literals are sound

(test the-default-body-decodes-to-itself
  ;; the control for every perturbation below: if this fails, so do they,
  ;; for the wrong reason
  (let ((body (body-literal)))
    (is (equal body (saved-state-form (decode-body body))))))

(test a-saved-state-built-from-a-literal-reads-back-as-that-literal
  ;; windows are listed in identifier order, the order SAVED-STATE-FORM gives
  (let ((body (body-literal :contexts (list (context-literal :name "mail")
                                            (other-context))
                            :windows (list (window-literal)
                                           (floating-window-literal)))))
    (is (equal body (saved-state-form (apply #'saved-state-of body))))))

;;; Encoding: the header

(test the-header-gives-the-format-and-the-session
  (let ((session '(38 1042 1796629000 512000000)))
    (with-input-from-string (stream (encode-snapshot (snapshot-of) session))
      (multiple-value-bind (format read-session problem)
          (read-restart-header stream)
        (is (eql +restart-state-format+ format))
        (is (equal session read-session))
        (is (null problem))))))

(test one-stream-carries-the-header-then-the-body
  ;; D1: the session reads the header, decides, then decodes the rest of the
  ;; same stream; the body reader must not expect the header again
  (let ((text (with-output-to-string (stream)
                (encode-restart-state (snapshot-of :contexts '((:tree (share-h () a))))
                                      '(1) stream))))
    (with-input-from-string (stream text)
      (is (equal '(1) (nth-value 1 (read-restart-header stream))))
      (let ((saved (decode-restart-state stream)))
        (is (equal '((1 () nil "a")) (fifth (saved-tree-of saved))))))))

(test a-header-of-another-format-is-still-read
  ;; the session discards it, not the header reader
  (with-input-from-string
      (stream (printed '(:orrery-restart-state :format 1 :session (1))))
    (multiple-value-bind (format session problem) (read-restart-header stream)
      (is (eql 1 format))
      (is (equal '(1) session))
      (is (null problem)))))

(test a-header-of-another-format-or-session-is-refused-before-the-body-is-read
  ;; the session reads the header, decides, and never decodes the body after it
  (let ((body '(:contexts "not contexts" :windows 7)))
    (is-problem "the body after the header" body)
    (dolist (header (list (header-for :format 1)
                          (header-for :format 4)
                          (header-for :session '(1 2 3 4))))
      (with-input-from-string (stream (restart-file-text body header))
        (multiple-value-bind (format session problem) (read-restart-header stream)
          (is (equal (getf (rest header) :format) format))
          (is (equal (getf (rest header) :session) session))
          (is (null problem))
          (is (equal (printed body)
                     (string-trim '(#\Newline #\Space) (uiop:slurp-input-stream :string stream)))
              "the header reader took something of the body"))))))

(test a-header-that-is-not-one-is-a-problem-not-a-signal
  (flet ((problem-of (text)
           (with-input-from-string (stream text)
             (multiple-value-bind (format session problem)
                 (read-restart-header stream)
               (is (null format))
               (is (null session))
               problem))))
    (is (stringp (problem-of "")) "an empty file")
    (is (stringp (problem-of "(:orrery-restart-state :format")) "a truncated header")
    (is (stringp (problem-of ")")) "a stray close")
    (is (stringp (problem-of "5")) "not a list")
    (is (stringp (problem-of "(:something-else :format 1 :session (1))"))
        "a header of something else")
    (is (stringp (problem-of "(:orrery-restart-state :format 1)"))
        "a header with no session")
    (is (stringp (problem-of "(:orrery-restart-state :format 1 :session (cl-user::x))"))
        "a session that is not plain data")
    (is (stringp (problem-of "(:orrery-restart-state :format \"1\" :session (1))"))
        "a format that is not an integer")))

;;; Encoding: what it keeps

(test a-snapshot-round-trips-through-encode-and-decode
  ;; nested containers, ratio and float params, ratio weights, marks on tiles
  ;; and floats, a named context and two unnamed, a policy, visited and floats shown
  ;; both ways
  (let ((snapshot
           (snapshot-of
            :contexts
            (list (list :tree '(master-stack (:ratio 3/5 :scale 0.25d0)
                                (a 2/3) ((share-v () b (c 1/2)) 3) d)
                        :floating '((f 1 (:fullscreen :off)))
                        :name "mail" :policy :last)
                  (list :tree (container 'overlay :params '(:overlay (:flag t :none nil))
                                         :children (list (child 'a 1 '(:maximized :on))
                                                         (child 'e 2)))
                        :visited-p nil :floats-shown-p nil)
                  (list :tree '(tabbed () a) :policy :after-focused))
            :windows '((f :box (1/4 1/4 1/2 1/2)))
            :focus '((0 . d) (0 . f) (2 . a)))))
    (multiple-value-bind (saved notes) (round-trip snapshot)
      (is (null notes) "notes: ~S" notes)
      (is (equal
           (body-literal
            :contexts
            (list (context-literal
                   :id "ctxa" :ordinal 1 :name "mail" :policy :last
                   :tree '(:container "222" ("ORRERY.MODEL" "MASTER-STACK")
                           (:master-stack (:ratio 3/5 :scale 0.25d0))
                           ((2/3 () nil "a")
                            (3 () nil (:container "223" ("ORRERY.MODEL" "SHARE-V") ()
                                   ((1 () nil "b") (1/2 () nil "c"))))
                            (1 () nil "d")))
                   :floating (list (floating-literal "f" :marks '(:fullscreen :off))))
                  (context-literal
                   :id "ctxb" :ordinal 2 :visited nil :floats-shown nil
                   :tree '(:container "224" ("ORRERY.MODEL" "OVERLAY")
                           (:overlay (:flag t :none nil))
                           ((1 (:maximized :on) nil "a") (2 () nil "e"))))
                  (context-literal
                   :id "ctxc" :ordinal 3 :policy :after-focused
                   :tree '(:container "225" ("ORRERY.MODEL" "TABBED") ()
                           ((1 () nil "a")))))
            :windows (mapcar (lambda (symbol)
                               (apply #'window-literal
                                      :identifier (string-downcase symbol)
                                      :id (format nil "w~(~A~)" symbol)
                                      (when (eq symbol 'f)
                                        '(:box (1/4 1/4 1/2 1/2)))))
                             '(a b c d e f))
            :focus '(("ctxa" . "d") ("ctxa" . "f") ("ctxc" . "a")))
           (saved-state-form saved))))))

(test a-context-round-trips-with-its-floats-hidden
  (let ((saved (round-trip
                (snapshot-of
                 :contexts '((:floats-shown-p nil)
                             ()
                             (:role :pinned :ordinal 0 :floats-shown-p nil))))))
    (is (saved-state-p saved) "the text did not decode")
    (when saved
      (is (equal '(nil t nil)
                 (mapcar #'saved-context-floats-shown-p
                         (saved-state-contexts saved)))))))

(test a-context-round-trips-with-its-own-style
  (let* ((own '((:inner-gap 0 :nested-gap nil :title-bars t) () (:title-bars nil)))
         (saved (round-trip
                 (snapshot-of
                  :contexts (loop for changes in own
                                  collect (list :style-changes changes))))))
    (is (saved-state-p saved) "the text did not decode")
    (when saved
      (is (equal own (mapcar #'saved-context-style-changes
                             (saved-state-contexts saved)))))))

(test a-child-width-round-trips
  ;; explicit and implicit widths on window and container children, at the root
  ;; and nested, one width above 2 and weights other than 1 beside some; a
  ;; floating window is saved without one and restores with none
  (let ((snapshot
          (snapshot-of
           :contexts '((:tree (run-h (:width 1/3)
                               (a 2 1/3)
                               (b 3)
                               ((share-h (:ratio 3/5)
                                 (c 3/2 1/2)
                                 (d 2)
                                 ((share-v () (e 1/2 5/2)) 1/2 5/2))
                                2)
                               ((share-v () (f 1 5/2) ((share-h () g) 1/3))
                                1 5/2))
                          :floating ((z 3/2 (:fullscreen :off))))))))
    (multiple-value-bind (saved notes) (round-trip snapshot)
      (is (null notes) "notes: ~S" notes)
      (is (equal
           '((2 () 1/3 "a")
             (3 () nil "b")
             (2 () nil (:container "223" ("ORRERY.MODEL" "SHARE-H")
                          (:share-h (:ratio 3/5))
                          ((3/2 () 1/2 "c")
                           (2 () nil "d")
                           (1/2 () 5/2
                            (:container "224" ("ORRERY.MODEL" "SHARE-V") ()
                             ((1/2 () 5/2 "e")))))))
             (1 () 5/2 (:container "225" ("ORRERY.MODEL" "SHARE-V") ()
                          ((1 () 5/2 "f")
                           (1/3 () nil
                            (:container "226" ("ORRERY.MODEL" "SHARE-H") ()
                             ((1 () nil "g"))))))))
           (fifth (saved-tree-of saved))))
      (multiple-value-bind (tree floating changed-p rebuild-notes)
          (rebuild-context (first (saved-state-contexts saved))
                           (snapshot-window-alist snapshot))
        (is (equal (detailed-tree-form
                    (only-tree (first (snapshot-contexts snapshot))))
                   (detailed-tree-form tree))
            "the rebuilt tree differs from the original")
        (is-false changed-p "the rebuild reports a change")
        (is (null rebuild-notes) "rebuild notes: ~S" rebuild-notes)
        (is (equal (list (floating-literal "z" :weight 3/2 :marks '(:fullscreen :off)))
                   (only-floating
                    (first (saved-state-contexts saved)))))
        (is (null (child-width (first floating)))
            "the rebuilt floating child has a non-nil width")))))

(test the-first-in-focused-policy-survives-a-restart
  (let ((snapshot (snapshot-of
                   :contexts '((:tree (share-h () a b) :policy :first-in-focused)))))
    (multiple-value-bind (saved notes) (round-trip snapshot)
      (is (null notes) "notes: ~S" notes)
      (is (eq :first-in-focused
              (saved-context-policy (first (saved-state-contexts saved))))
          "the saved policy"))))

(test window-facts-round-trip
  ;; both request flags true and false, a box, a size, a list-valued attribute,
  ;; and a window no cell holds
  (let ((snapshot
          (snapshot-of
           :contexts '((:tree (share-h () a b d)))
           :windows '((a :box (1/4 1/4 1/2 1/2)
                         :attributes (("role" . "scratch"))
                         :fullscreen-requested-p t)
                      (b :width 640 :height 480
                         :attributes (("tags" "x" "y"))
                         :maximize-requested-p t)
                      (c :box (0 0 1 1/3)
                         :fullscreen-requested-p t :maximize-requested-p t)))))
    (is (equal
         (list (window-literal :identifier "a" :id "wa" :box '(1/4 1/4 1/2 1/2)
                               :attributes '(("role" . "scratch"))
                               :fullscreen-requested t)
               (window-literal :identifier "b" :id "wb" :size '(640 480)
                               :attributes '(("tags" "x" "y"))
                               :maximize-requested t)
               (window-literal :identifier "c" :id "wc" :box '(0 0 1 1/3)
                               :fullscreen-requested t :maximize-requested t)
               (window-literal :identifier "d" :id "wd"))
         (getf (saved-state-form (round-trip snapshot)) :windows)))))

;;; Encoding: a window without facts

(test a-window-without-an-identifier-is-left-out-and-its-leaf-is-gone
  ;; g: river gave it no identifier. It leaves the facts, the floats and the
  ;; focus; its leaf keeps its place as :gone. rejects: pruning the leaf,
  ;; keeping its floating entry or focus entry, or writing it without facts
  (multiple-value-bind (saved notes)
      (round-trip (snapshot-of
                   :contexts '((:tree (share-h () a g) :floating (f g)))
                   :windows '((f :box (1/4 1/4 1/2 1/2)))
                   :without-facts '(g)
                   :focus '((0 . g) (0 . a) (0 . f))))
    (declare (ignore notes))
    (is (equal
         (body-literal
          :contexts
          (list (context-literal
                 :id "ctxa"
                 :tree '(:container "222" ("ORRERY.MODEL" "SHARE-H") ()
                         ((1 () nil "a") (1 () nil :gone)))
                 :floating (list (floating-literal "f"))))
          :windows (list (window-literal :identifier "a" :id "wa")
                         (window-literal :identifier "f" :id "wf"
                                         :box '(1/4 1/4 1/2 1/2)))
          :focus '(("ctxa" . "a") ("ctxa" . "f")))
         (saved-state-form saved)))))

(test a-window-closed-and-not-reaped-is-left-out-and-its-leaf-is-gone
  ;; h: closed, and the sequence that published it has not yet reaped it, so
  ;; it is absent from the snapshot's windows; here it sits in a nested
  ;; container and is the only window of the second context
  (multiple-value-bind (saved notes)
      (round-trip (snapshot-of
                   :contexts '((:tree (master-stack (:ratio 3/5)
                                       a (share-v () b h)))
                               (:tree (overlay () h)))
                   :without-facts '(h)
                   :focus '((1 . h) (0 . b))))
    (declare (ignore notes))
    (is (equal
         (body-literal
          :contexts
          (list (context-literal
                 :id "ctxa"
                 :tree '(:container "222" ("ORRERY.MODEL" "MASTER-STACK")
                         (:master-stack (:ratio 3/5))
                         ((1 () nil "a")
                          (1 () nil (:container "223" ("ORRERY.MODEL" "SHARE-V") ()
                                 ((1 () nil "b") (1 () nil :gone)))))))
                (context-literal
                 :id "ctxb" :ordinal 2
                 :tree '(:container "224" ("ORRERY.MODEL" "OVERLAY") ()
                         ((1 () nil :gone)))))
          :windows (list (window-literal :identifier "a" :id "wa")
                         (window-literal :identifier "b" :id "wb"))
          :focus '(("ctxa" . "b")))
         (saved-state-form saved)))))

;;; Encoding: values outside the domain

(defun saved-params-of (tree)
  "(values params notes): the params of the TREE container as the codec saves
and reads them back."
  (multiple-value-bind (saved notes problem)
      (round-trip (snapshot-of :contexts (list (list :tree tree))))
    (is (not (null saved)) "the text did not decode: ~A" problem)
    (values (and saved (fourth (saved-tree-of saved))) notes)))

(test a-rules-entry-survives-save-and-restore-under-its-key
  ;; params are stored per rule: :master-stack and :tabbed each keep an entry
  (let ((params '(:master-stack (:ratio 3/5 :left-max 2) :tabbed (:bar-height 20))))
    (is (equal params (saved-params-of
                       (container 'master-stack :params params
                                               :children (list (child 'a) (child 'b))))))))

(test an-unsaveable-param-leaves-the-rest-of-its-entry-and-is-noted-under-the-rules-key
  (multiple-value-bind (params notes)
      (saved-params-of (container 'master-stack
                                  :params (list :master-stack (list :ratio 3/5 :hook #'car))
                                  :children (list (child 'a) (child 'b))))
    (is (equal '(:master-stack (:ratio 3/5)) params))
    (is (note-mentions-p "master-stack" notes) "notes: ~S" notes)
    (is (note-mentions-p "hook" notes) "notes: ~S" notes)))

(test a-param-stored-at-its-default-survives-a-restart
  (with-rule-defaults '((share-h :size 1/3 :gap 5))
    (let* ((tree (container-with-param (tree-of '(share-h () a b)) :size 1/3))
           (snapshot (snapshot-of :contexts (list (list :tree tree))))
           (saved (round-trip snapshot))
           (context (first (saved-state-contexts saved))))
      (is (equal '(:share-h (:size 1/3)) (fourth (only-tree context)))
          "the saved params")
      (setf (rule-defaults 'share-h) '(:size 1/2 :gap 9))
      (let ((restored (rebuild-context context (snapshot-window-alist snapshot))))
        (is (eql 1/3 (getf (rule-params restored) :size)))
        (is (eql 9 (getf (rule-params restored) :gap)))))))

(test a-file-of-the-previous-format-is-not-the-current-one
  (with-input-from-string (stream (restart-file-text (body-literal) (header-for :format 5)))
    (is (not (eql +restart-state-format+ (read-restart-header stream))))))

(defun params-after-round-trip (params)
  "(values params notes): the params of a two-window share-h container that
holds PARAMS, as decoded, and the notes the encoder made. A text that does not
decode fails the calling test."
  (multiple-value-bind (saved notes problem)
      (round-trip (snapshot-of :contexts (list (list :tree `(share-h ,params a b)))))
    (is (not (null saved)) "the text did not decode: ~A" problem)
    (values (and saved (fourth (saved-tree-of saved))) notes)))

(test a-function-valued-param-is-left-out-and-noted
  (multiple-value-bind (params notes)
      (params-after-round-trip (list :ratio 3/5 :hook #'car))
    (is (equal '(:share-h (:ratio 3/5)) params))
    (is (note-mentions-p "hook" notes) "notes: ~S" notes)))

(test an-infinite-float-param-is-left-out-and-noted
  (multiple-value-bind (params notes)
      (params-after-round-trip
       (list :ratio 3/5 :stretch sb-ext:double-float-positive-infinity))
    (is (equal '(:share-h (:ratio 3/5)) params))
    (is (note-mentions-p "stretch" notes) "notes: ~S" notes)))

(test a-param-whose-value-is-a-non-keyword-symbol-is-left-out-and-noted
  ;; rejects: writing a symbol with no home package as a saved rule
  (multiple-value-bind (params notes)
      (params-after-round-trip (list :ratio 3/5 :mode (make-symbol "TILE")))
    (is (equal '(:share-h (:ratio 3/5)) params))
    (is (note-mentions-p "mode" notes) "notes: ~S" notes))
  ;; only a param's whole value may be a saved rule, never a symbol in a list
  (multiple-value-bind (params notes)
      (params-after-round-trip (list :ratio 3/5 :mode '(tile 1)))
    (is (equal '(:share-h (:ratio 3/5)) params))
    (is (note-mentions-p "mode" notes) "notes: ~S" notes)))

(test a-param-that-only-looks-like-a-saved-rule-comes-back-as-it-was
  ;; rejects: treating a proper list tagged :rule as a saved rule
  (dolist (value (list '(:rule "ORRERY.MODEL" "TABBED")
                       '(:rule "ORRERY.MODEL")))
    (let* ((snapshot (snapshot-of
                      :contexts
                      (list (list :tree
                                  (list 'share-h (list :shape value) 'a 'b)))))
           (windows (snapshot-window-alist snapshot)))
      (multiple-value-bind (saved notes) (round-trip snapshot)
        (is (not (null saved)) "~S: the text did not decode" value)
        (is (null notes) "~S: notes ~S" value notes)
        (when saved
          (is (equal (list :share-h (list :shape value))
                     (fourth (saved-tree-of saved)))
              "~S: the saved params differ" value)
          (multiple-value-bind (tree floating changed-p rebuild-notes)
              (rebuild-context (first (saved-state-contexts saved)) windows)
            (declare (ignore floating))
            (is-false changed-p "~S: the rebuild reports a change" value)
            (is (null rebuild-notes) "~S: rebuild notes ~S" value rebuild-notes)
            (is (equal (list :share-h (list :shape value))
                       (container-params tree))
                "~S: the rebuilt params differ" value)))))))

(test a-strips-column-rule-survives-a-restart
  ;; rejects: dropping the symbol at save, or not resolving the saved rule back
  (with-column-rule ('share-v)
    (let* ((snapshot (snapshot-of
                      :contexts
                      (list (list :tree '(run-h (:column-rule tabbed :width 1/3)
                                              a b)))))
           (windows (snapshot-window-alist snapshot)))
      (multiple-value-bind (saved notes) (round-trip snapshot)
        (is (not (null saved)) "the text did not decode")
        (is (null notes) "notes: ~S" notes)
        (when saved
          (is (equal '(:run-h (:column-rule
                               (:rule "ORRERY.MODEL" . "TABBED")
                               :width 1/3))
                     (fourth (saved-tree-of saved))))
          (multiple-value-bind (tree floating changed-p rebuild-notes)
              (rebuild-context (first (saved-state-contexts saved)) windows)
            (declare (ignore floating))
            (is-false changed-p "the rebuild reports a change")
            (is (null rebuild-notes) "rebuild notes: ~S" rebuild-notes)
            (is (equal '(:run-h (:column-rule tabbed :width 1/3))
                       (container-params tree)))
            (is (eq 'tabbed (getf (second (container-params tree))
                                  :column-rule)))
            (is-tree '(run-h (:column-rule tabbed :width 1/3)
                             (tabbed () a x) b)
                     (tree-insert tree 'x '(:beside a :bottom)))))))
    ;; a container below the root resolves its saved rule too
    (let* ((snapshot (snapshot-of
                      :contexts
                      '((:tree (share-h () (run-h (:column-rule tabbed) a b)
                                        c)))))
           (windows (snapshot-window-alist snapshot)))
      (multiple-value-bind (saved notes) (round-trip snapshot)
        (is (not (null saved)) "the nested text did not decode")
        (is (null notes) "nested notes: ~S" notes)
        (when saved
          (multiple-value-bind (tree floating changed-p rebuild-notes)
              (rebuild-context (first (saved-state-contexts saved)) windows)
            (declare (ignore floating))
            (is-false changed-p "the nested rebuild reports a change")
            (is (null rebuild-notes) "nested notes: ~S" rebuild-notes)
            (is (equal '(:run-h (:column-rule tabbed))
                       (container-params (tree-container-of tree 'a))))))))))

(test a-param-with-a-non-keyword-key-is-left-out-and-noted
  ;; a user rule's private key, with a value that is itself plain data
  (multiple-value-bind (params notes)
      (params-after-round-trip (list :ratio 3/5 'gap 1/2))
    (is (equal '(:share-h (:ratio 3/5)) params))
    (is (note-mentions-p "gap" notes) "notes: ~S" notes)))

(test plain-data-params-are-kept-and-need-no-note
  ;; the filter must not over-reach: keywords, t, nil, strings, ratios, finite
  ;; floats and nested proper lists are all in the domain
  (let ((params (list :a :b :c t :d nil :e "text" :f 1/3 :g 1.5d0 :h '(1 (2 "x") :k))))
    (multiple-value-bind (kept notes) (params-after-round-trip params)
      (is (equal (list :share-h params) kept))
      (is (null notes)))))

(test a-widths-entry-round-trips
  ;; run-h's preset list survives as data, beside the settings of its slide, and
  ;; an explicit nil is not absent
  (let ((params '(:run-h (:width 1/3 :widths (1/4 1/2 2/3)
                          :duration 120 :easing :linear))))
    (multiple-value-bind (saved notes)
        (saved-params-of (container 'run-h :params params
                                            :children (list (child 'a)
                                                            (child 'b))))
      (is (equal params saved))
      (is (null notes))))
  (multiple-value-bind (saved notes)
      (saved-params-of (container 'run-h :params '(:run-h (:widths nil))
                                          :children (list (child 'a) (child 'b))))
    (is (equal '(:run-h (:widths nil)) saved))
    (is (null notes))))

(test a-rule-with-no-package-is-written-as-nil-and-noted
  (with-rules ((private))
    (multiple-value-bind (saved notes problem)
        (round-trip (snapshot-of :contexts (list (list :tree `(,private () a b)))))
      (is (not (null saved)) "the text did not decode: ~A" problem)
      (is (null (third (saved-tree-of saved))))
      (is (= 1 (length notes)) "notes: ~S" notes))))

(test encoding-reads-no-rule-traits
  ;; RV-074 F-15: the encoder runs on the saver thread, and a rule's traits
  ;; belong to the WM thread. A one-child container is collapsed by normalise
  ;; only while its rule is transparent, so an encoder that normalised, or
  ;; read transparency at all, would write different text once the traits
  ;; change after the snapshot is taken.
  (let* ((snapshot (snapshot-of
                    :contexts '((:tree (share-h () (share-v () a) b)))))
         (transparent (encode-snapshot snapshot)))
    (with-rule-traits (('share-h :transparent-p nil)
                       ('share-v :transparent-p nil))
      (is (string= transparent (encode-snapshot snapshot))
          "the text changed with the rules' transparency"))))

;;; Decoding: the control, and the order of reading

(test decoding-a-body-with-a-floating-window-and-a-second-context-succeeds
  ;; the positive twin of the membership and uniqueness checks below
  (let ((body (body-literal
               :contexts (list (context-literal
                                :floating (list (floating-literal "deadbeef0001"
                                                                  :marks '(:fullscreen :off))))
                               (other-context))
               :windows (list (window-literal) (floating-window-literal)))))
    (is (equal body (saved-state-form (decode-body body))))))

(test two-unnamed-contexts-are-allowed
  (is (saved-state-p
       (decode-body (body-literal :contexts (list (context-literal :name nil)
                                                  (other-context :name nil)))))))

(test the-current-pad-survives-encoding-and-decoding
  (loop for (description pad) in (list (list "shown" (pad-literal))
                                       (list "shown, the keyboard elsewhere"
                                             (pad-literal :keyboard nil))
                                       (list "hidden" (pad-literal :shown nil :keyboard nil))
                                       (list "none" nil))
        do (let ((saved (round-trip (snapshot-of :pad pad))))
             (is (saved-state-p saved) "~A: the file was refused" description)
             (is (equal pad (and saved (only-pad saved))) "~A" description))))

(test the-current-pad-may-name-a-context-of-the-file
  ;; its id is a reference: not one more id, which would be a repeated one
  (is (saved-state-p
       (decode-body (body-literal
                     :contexts (list (context-literal)
                                     (other-context :role :pad :name "term" :ordinal 0))
                     :pad (pad-literal :id "b8r5y3z"))))))

(test a-focus-entry-naming-nothing-the-state-holds-is-not-a-problem
  ;; it is dropped when the restore applies
  (is (saved-state-p
       (decode-body (body-literal :focus '(("zzzzzzz" . "a1b2c3d4e5f6")
                                           ("k3m9q2x" . "nothing-by-this-name")))))))

(test atoms-and-t-and-nil-are-data
  (is (saved-state-p
       (decode-body
        (in-context :tree (saved-tree-literal
                           :params '(:master-stack (:flag t :none nil))))))))

;;; Decoding: malformed shapes

(test an-atom-that-is-not-a-keyword-t-or-nil-is-a-problem
  (are-problems
    ("a symbol as a param value"
     (in-context :tree (saved-tree-literal :params '(:mode cl-user::tile))))
    ("a symbol as a policy"
     (in-context :policy 'last))
    ("a symbol as a window attribute value"
     (body-literal :windows (list (window-literal :attributes '(("a" . cl-user::b))))))))

(test the-body-must-hold-each-key-once
  (are-problems
    ("not a list" "contexts")
    ("no focus" (list :contexts (list (context-literal))
                      :windows (list (window-literal)) :pad nil))
    ("no pad" (alexandria:remove-from-plist (body-literal) :pad))
    ("an unknown key" (list* :extra 1 (body-literal)))
    ("a repeated key" (append (body-literal) (list :focus nil)))
    ("an odd plist" (append (body-literal) (list :extra)))))

(test each-context-check-is-made
  (are-problems
    ("no context" (body-literal :contexts '()))
    ("contexts that are not a list" (list :contexts 5 :windows () :focus ()
                                          :pad nil))
    ("a context that is not a plist" (body-literal :contexts '("k3m9q2x")))
    ("a context with no id"
     (body-literal :contexts (list (alexandria:remove-from-plist
                                    (context-literal) :id))))
    ("a context with an unknown key"
     (body-literal :contexts (list (list* :extra 1 (context-literal)))))
    ("an id that is not a string" (in-context :id 42))
    ("an ordinal of zero" (in-context :ordinal 0))
    ("a negative ordinal" (in-context :ordinal -1))
    ("an ordinal that is not an integer" (in-context :ordinal 3/2))
    ("an ordinal that is a string" (in-context :ordinal "1"))
    ("a name that is not a string" (in-context :name 5))
    ("a policy that is no policy" (in-context :policy :middle))
    ("a policy that is a string" (in-context :policy "last"))
    ("a visited flag that is not a boolean" (in-context :visited 1))
    ("a floats-shown flag that is not a boolean" (in-context :floats-shown 1))
    ("a context with no floats-shown flag"
     (body-literal :contexts (list (alexandria:remove-from-plist
                                    (context-literal) :floats-shown))))
    ("a style that is not a plist" (in-context :style 5))
    ("a style with a setting no context has" (in-context :style '(:font-size 12)))
    ("a style that gives a setting twice"
     (in-context :style '(:title-bars t :title-bars nil)))
    ("a style with a negative gap" (in-context :style '(:inner-gap -1)))
    ("a style with no inner gap value" (in-context :style '(:inner-gap nil)))
    ("a style with a nested gap that is no count" (in-context :style '(:nested-gap "2")))
    ("a style with a title flag that is not a boolean" (in-context :style '(:title-bars 1)))
    ("two contexts with one id"
     (body-literal :contexts (list (context-literal)
                                   (other-context :id "k3m9q2x"))))
    ("two contexts with one ordinal"
     (body-literal :contexts (list (context-literal)
                                   (other-context :ordinal 1))))
    ("two contexts with one name"
     (body-literal :contexts (list (context-literal :name "mail")
                                   (other-context :name "mail"))))))

(test each-tree-check-is-made
  (are-problems
    ("a tree that is not a list" (in-context :tree "p7w4n8d"))
    ("a tree that is not a container"
     (in-context :tree (cons :tile (rest (saved-tree-literal)))))
    ("a container with a missing part"
     (in-context :tree '(:container "p7w4n8d" ("ORRERY.MODEL" "MASTER-STACK") ())))
    ("a container with an extra part"
     (in-context :tree (append (saved-tree-literal) '(nil))))
    ("a container id that is not a string" (in-context :tree (saved-tree-literal :id 7)))
    ("a rule that is a bare string"
     (in-context :tree (saved-tree-literal :rule "MASTER-STACK")))
    ("a rule of one string"
     (in-context :tree (saved-tree-literal :rule '("ORRERY.MODEL"))))
    ("a rule of three strings"
     (in-context :tree (saved-tree-literal :rule '("A" "B" "C"))))
    ("a rule with a number in it"
     (in-context :tree (saved-tree-literal :rule '("ORRERY.MODEL" 5))))
    ("params of odd length" (in-context :tree (saved-tree-literal :params '(:ratio))))
    ("a rule's entry of odd length"
     (in-context :tree (saved-tree-literal :params '(:master-stack (:left-max)))))
    ("a param with a string key"
     (in-context :tree (saved-tree-literal :params '("ratio" 3/5))))
    ("a param whose value is a dotted pair"
     (in-context :tree (saved-tree-literal :params '(:ratio (1 . 2)))))
    ("a saved rule whose symbol is not a string"
     (in-context :tree (saved-tree-literal
                        :params '(:master-stack
                                  (:column-rule (:rule "A" . 5))))))
    ("a saved rule whose package is not a string"
     (in-context :tree (saved-tree-literal
                        :params '(:master-stack
                                  (:column-rule (:rule 5 . "B"))))))
    ("a saved rule with no package"
     (in-context :tree (saved-tree-literal
                        :params '(:master-stack
                                  (:column-rule (:rule . "B"))))))
    ("a saved rule with an extra part"
     (in-context :tree (saved-tree-literal
                        :params '(:master-stack
                                  (:column-rule (:rule "A" "B" . "C"))))))
    ("a dotted pair under another tag"
     (in-context :tree (saved-tree-literal
                        :params '(:master-stack
                                  (:column-rule (:other "A" . "B"))))))
    ("a saved rule nested in a list value"
     (in-context :tree (saved-tree-literal
                        :params '(:master-stack
                                  (:column-rule
                                   ((:rule "ORRERY.MODEL" . "TABBED")))))))
    ("children that are not a list" (in-context :tree (saved-tree-literal :children 5)))
    ("a child that is not a list" (in-context :tree (saved-tree-literal :children '(5))))
    ("a child of two parts"
     (in-context :tree (saved-tree-literal :children '((1 "a1b2c3d4e5f6")))))
    ("a child of three parts, as format 4 wrote it"
     (in-context :tree (saved-tree-literal :children '((1 () "a1b2c3d4e5f6")))))
    ("a child of five parts"
     (in-context :tree (saved-tree-literal
                        :children '((1 () nil "a1b2c3d4e5f6" :extra)))))
    ("an item that is a number"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal 5)))))
    ("an embed of nothing"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal '(:embed))))))
    ("an embed of a context whose id is none"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal '(:embed "Home"))))))
    ("a float that is an embed"
     (with-floating-entries (floating-literal '(:embed "k3m9q2x"))))
    ("a float with an embed in it"
     (with-floating-entries (floating-literal
                             (saved-tree-literal
                              :id "h5t2v6c"
                              :children (list (saved-child-literal '(:embed "k3m9q2x")))))))
    ("an item that is a keyword other than :gone"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal :here)))))
    ("an item that is a malformed container"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         (empty-tree-literal 7))))))
    ("a weight of zero"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         "a1b2c3d4e5f6" :weight 0)))))
    ("a negative weight"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         "a1b2c3d4e5f6" :weight -1/2)))))
    ("a weight that is a float"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         "a1b2c3d4e5f6" :weight 1.5d0)))))
    ("a weight that is a string"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         "a1b2c3d4e5f6" :weight "1")))))
    ("marks of an unknown zoom"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         "a1b2c3d4e5f6"
                                         :marks '(:zoomed :on))))))
    ("marks with an unknown state"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         "a1b2c3d4e5f6"
                                         :marks '(:maximized :maybe))))))
    ("marks that name a zoom twice"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         "a1b2c3d4e5f6"
                                         :marks '(:maximized :on
                                                  :maximized :off))))))
    ("marks of odd length"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         "a1b2c3d4e5f6"
                                         :marks '(:maximized))))))))

(test a-malformed-child-width-is-a-problem
  (flet ((body (width &optional (item "a1b2c3d4e5f6"))
           (in-context :tree (saved-tree-literal
                              :children (list (saved-child-literal item :width width))))))
    (dolist (width '(0 -1/2 0.5d0 "1/3" :half t (1/3)))
      (is-problem (format nil "a window's width of ~S" width) (body width)))
    (is-problem "a container's width of 0" (body 0 (empty-tree-literal "h5t2v6c")))
    (is-problem "a nested window's width of 0"
                (body nil (saved-tree-literal
                           :id "h5t2v6c"
                           :children (list (saved-child-literal "a1b2c3d4e5f6" :width 0)))))
    ;; the positive twin, the container's included: no upper bound
    (dolist (good (list (body nil) (body 1/3) (body 2) (body 5/2) (body 1000)
                        (body 1/3 (empty-tree-literal "h5t2v6c"))))
      (let ((saved (decode-body good)))
        (is (and saved (equal good (saved-state-form saved)))
            "~S did not come back as written" good)))))

(test a-tree-at-the-depth-bound-decodes-and-one-level-deeper-is-a-problem
  ;; rejects: no bound (the 65-deep tree decodes), a bound one off either way
  (let ((at-bound (body-literal :contexts (list (context-literal
                                                 :tree (nested-tree-literal
                                                        +restart-state-max-depth+))))))
    (is (equal at-bound (saved-state-form (decode-body at-bound)))
        "a tree at the bound did not decode"))
  (is-problem "one level past the bound"
              (in-context :tree (nested-tree-literal
                                 (1+ +restart-state-max-depth+)))))

(test each-membership-check-is-made
  (are-problems
    ("an identifier twice in one tree"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal "a1b2c3d4e5f6")
                                        (saved-child-literal "a1b2c3d4e5f6")))))
    ("an identifier at the root and in a nested container"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal "a1b2c3d4e5f6")
                                        (saved-child-literal
                                         (saved-tree-literal :id "h5t2v6c"))))))
    ("an identifier in the tree and in the floating list"
     (body-literal
      :contexts (list (context-literal
                       :tree (saved-tree-literal
                              :children (list (saved-child-literal "a1b2c3d4e5f6")
                                              (saved-child-literal "deadbeef0001")))
                       :floating (list (floating-literal "deadbeef0001"))))
      :windows (list (window-literal) (floating-window-literal))))
    ("an identifier twice in the floating list"
     (with-floating-entries (floating-literal "deadbeef0001")
                            (floating-literal "deadbeef0001" :weight 2)))
    ("an identifier in the tree and inside a floating container"
     (with-floating-entries (floating-literal (saved-tree-literal :id "h5t2v6c"))))
    ("an identifier in two floats, one a container"
     (with-floating-entries (floating-literal "deadbeef0001")
                            (floating-literal (saved-tree-literal
                                               :id "h5t2v6c"
                                               :children (list (saved-child-literal
                                                                "deadbeef0001"))))))
    ("an identifier inside a floating container with no facts"
     (with-floating-entries (floating-literal (saved-tree-literal
                                               :id "h5t2v6c"
                                               :children (list (saved-child-literal
                                                                "ffffffffffff"))))))
    ("a floating container that is malformed"
     (with-floating-entries (floating-literal '(:container "h5t2v6c"))))
    ("a floating container with the id of one in the tree"
     (with-floating-entries (floating-literal (empty-tree-literal "p7w4n8d"))))
    ("a nested tree identifier with no facts"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         (saved-tree-literal
                                          :id "h5t2v6c"
                                          :children (list (saved-child-literal
                                                           "ffffffffffff"))))))))
    ("a tree identifier with no facts"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal "ffffffffffff")))))
    ("a floating identifier with no facts"
     (in-context :floating (list (floating-literal "ffffffffffff"))))
    ("a floating entry with no box"
     (with-floating-entries (floating-literal "deadbeef0001" :box nil)))
    ("a floating entry whose box has no width"
     (with-floating-entries (floating-literal "deadbeef0001" :box '(1/4 1/4 0 1/2))))
    ("a floating entry that is :gone"
     (in-context :floating (list (floating-literal :gone))))
    ("a floating entry of three parts, as format 7 wrote it"
     (with-floating-entries '(1 () "deadbeef0001")))
    ("a floating entry with a width, as a tree child has"
     (with-floating-entries '(1 () 1/3 "deadbeef0001")))
    ("a floating weight that is zero"
     (with-floating-entries (floating-literal "deadbeef0001" :weight 0)))
    ("a floating entry with bad marks"
     (with-floating-entries (floating-literal "deadbeef0001" :marks '(:maximized))))))

(test each-window-check-is-made
  (are-problems
    ("windows that are not a list" (list :contexts (list (context-literal))
                                         :windows 5 :focus () :pad nil))
    ("a window that is not a plist" (body-literal :windows '("a1b2c3d4e5f6")))
    ("a window with no id"
     (body-literal :windows (list (alexandria:remove-from-plist
                                   (window-literal) :id))))
    ("a window with an unknown key"
     (body-literal :windows (list (list* :extra 1 (window-literal)))))
    ("an identifier that is not a string" (plus-window :identifier 5))
    ("an id that is not a string" (plus-window :id 5))
    ("a box of three numbers" (plus-window :box '(1/4 1/4 1/2)))
    ("a box with a zero width" (plus-window :box '(1/4 1/4 0 1/2)))
    ("a box with a negative height" (plus-window :box '(1/4 1/4 1/2 -1/2)))
    ("a box with a float" (plus-window :box '(0.25d0 1/4 1/2 1/2)))
    ("a box that is not a list" (plus-window :box 5))
    ("a size that is not a list" (plus-window :size 5))
    ("a size of one number" (plus-window :size '(640)))
    ("a size with a negative width" (plus-window :size '(-1 480)))
    ("a size with a height that is not an integer" (plus-window :size '(640 1/2)))
    ("attributes outside the grammar"
     (plus-window :attributes '(("bad key" . "x"))))
    ("attributes with a duplicate key"
     (plus-window :attributes '(("a" . "1") ("a" . "2"))))
    ("attributes with an empty list value" (plus-window :attributes '(("a"))))
    ("attributes that are not an alist" (plus-window :attributes "a"))
    ("a fullscreen flag that is not a boolean" (plus-window :fullscreen-requested 1))
    ("a maximize flag that is not a boolean" (plus-window :maximize-requested :yes))
    ("two windows with one identifier"
     (plus-window :identifier "a1b2c3d4e5f6"))
    ("two windows with one id" (plus-window :id "q6n3w9e"))))

(test each-id-check-is-made
  (are-problems
    ("a context id outside the alphabet (an l)" (in-context :id "k3m9q2l"))
    ("a context id outside the alphabet (a zero)" (in-context :id "k3m9q20"))
    ("a context id outside the alphabet (upper case)" (in-context :id "K3M9Q2X"))
    ("a context id that is empty" (in-context :id ""))
    ("a container id outside the alphabet"
     (in-context :tree (saved-tree-literal :id "p7w4n8!")))
    ("a container id that is empty" (in-context :tree (saved-tree-literal :id "")))
    ("a nested container id outside the alphabet"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal
                                         (empty-tree-literal "p7w4 8d"))))))
    ("a window id outside the alphabet" (plus-window :id "t4v8c2o"))
    ("a window id that is empty" (plus-window :id ""))
    ("a container id shared with a context"
     (in-context :tree (saved-tree-literal :id "k3m9q2x")))
    ("a container id shared with a window"
     (in-context :tree (saved-tree-literal :id "q6n3w9e")))
    ("a window id shared with a context" (plus-window :id "k3m9q2x"))
    ("two containers with one id"
     (in-context :tree (saved-tree-literal
                        :children (list (saved-child-literal "a1b2c3d4e5f6")
                                        (saved-child-literal
                                         (empty-tree-literal "p7w4n8d"))))))
    ("two containers with one id in two contexts"
     (body-literal :contexts (list (context-literal)
                                   (other-context
                                    :tree (saved-tree-literal :id "p7w4n8d")))))))

(test each-focus-check-is-made
  (are-problems
    ("a focus that is not a list" (body-literal :focus 5))
    ("a focus entry that is not a pair" (body-literal :focus '("a1b2c3d4e5f6")))
    ("a focus entry whose context is not a string"
     (body-literal :focus '((5 . "a1b2c3d4e5f6"))))
    ("a focus entry whose window is not a string"
     (body-literal :focus '(("k3m9q2x" . 5))))
    ("a focus entry whose window is a list"
     (body-literal :focus '(("k3m9q2x" "a1b2c3d4e5f6"))))))

(test each-current-pad-check-is-made
  ;; each is refused by the check it names, not by another that happens to fail
  (loop for (description pad fragment)
          in (list (list "not a list" 5 "current pad is not a list")
                   (list "no id" '(:shown t :keyboard t) "has no :ID")
                   (list "no shown flag" '(:id "k3m9q2x" :keyboard t) "has no :SHOWN")
                   (list "no keyboard flag" '(:id "k3m9q2x" :shown t) "has no :KEYBOARD")
                   (list "a repeated key" (append (pad-literal) (list :shown t))
                         "gives a key twice")
                   (list "an unknown key" (list* :extra 1 (pad-literal)) "unknown key")
                   (list "an id that is not minted" (pad-literal :id "not an id")
                         "not a minted id")
                   (list "a shown flag that is not a boolean" (pad-literal :shown 1)
                         "shown flag")
                   (list "a keyboard flag that is not a boolean"
                         (pad-literal :keyboard :yes) "keyboard flag"))
        do (multiple-value-bind (saved problem) (decode-body (body-literal :pad pad))
             (is (null saved) "~A: decoded" description)
             (is (search fragment problem) "~A: the problem is ~S" description problem))))

;;; Decoding: text that is not data

(test a-truncated-file-is-a-problem
  (let ((text (restart-file-text (body-literal))))
    (is-text-problem "cut inside the body"
                     (subseq text 0 (- (length text) 10)))
    (is-text-problem "cut after the header"
                     (subseq text 0 (1+ (position #\Newline text))))
    (is-text-problem "an empty file" "")))

(test text-that-is-not-a-form-is-a-problem
  (is-text-problem "a stray close in the body"
                   (format nil "~A~%)" (printed (header-literal))))
  (is-text-problem "an unreadable symbol"
                   (format nil "~A~%(:contexts no-such-package:x)"
                           (printed (header-literal)))))

(defvar *reader-probe* nil
  "Set to T by anything the reader runs: a file must not make it so.")

(defstruct restart-probe
  (ran (setf *reader-probe* t)))

(defun is-read-refused (description body-text)
  "Check that a file whose body is BODY-TEXT is a problem and that nothing the
text names ran, even with *READ-EVAL* true outside the codec."
  (setf *reader-probe* nil)
  (let ((*read-eval* t))
    (is-text-problem description
                     (format nil "~A~%~A" (printed (header-literal)) body-text)))
  (is (null *reader-probe*) "~A: the reader ran the file's code" description))

(test the-reader-refuses-a-structure-literal-and-runs-nothing
  ;; #S would run the structure's constructor, and with it the slot's
  ;; initform, even with *read-eval* nil
  (is-read-refused "#S"
                   "(:contexts #S(ORRERY/TESTS::RESTART-PROBE) :windows () :focus ())"))

(test the-reader-refuses-a-label-and-ends
  ;; #1= builds a circular list a validating walk would never leave
  (is-read-refused "#1="
                   "(:contexts #1=(:a . #1#) :windows () :focus ())"))

(test the-reader-refuses-a-read-time-evaluation-and-runs-nothing
  (is-read-refused "#."
                   "(:contexts #.(setf ORRERY/TESTS::*READER-PROBE* t) :windows () :focus ())"))

(test the-reader-refuses-quote-backquote-and-comma
  (is-read-refused "quote" "(:contexts 'x :windows () :focus ())")
  (is-read-refused "backquote" "(:contexts `x :windows () :focus ())")
  (is-read-refused "comma" "(:contexts ,x :windows () :focus ())"))

(test the-header-reader-refuses-hash-forms-and-runs-nothing
  (setf *reader-probe* nil)
  (let ((*read-eval* t))
    (with-input-from-string
        (stream "(:orrery-restart-state :format #.(setf ORRERY/TESTS::*READER-PROBE* t) :session 1)")
      (multiple-value-bind (format session problem) (read-restart-header stream)
        (is (null format))
        (is (null session))
        (is (stringp problem)))))
  (is (null *reader-probe*) "the reader ran the header's code"))

;;; The ids of a saved state

(test the-ids-of-a-saved-state-are-every-context-container-and-window-id
  (let* ((state (saved-state-of
                 :contexts (list (context-literal
                                  :tree (saved-tree-literal
                                         :children (list
                                                    (saved-child-literal "a1b2c3d4e5f6")
                                                    (saved-child-literal
                                                     (empty-tree-literal "h5t2v6c")))))
                                 (other-context))
                 :windows (list (window-literal)
                                (floating-window-literal))))
         (ids (saved-state-ids state))
         (expected '("k3m9q2x" "b8r5y3z"
                     "p7w4n8d" "h5t2v6c" "m2k7j4g"
                     "q6n3w9e" "t4v8c2m")))
    (is (alexandria:set-equal expected ids :test #'string=)
        "ids ~S, expected ~S" ids expected)
    (is (= (length expected) (length ids)) "an id appears twice in ~S" ids)))

(test an-interrupt-is-no-fault-of-a-saved-state
  ;; RV-085 F-4: the read and the restore's build condemn the file only for
  ;; these; an interrupt says orrery was stopped, not that the file is bad
  (is (typep (make-condition 'simple-error) 'restart-state-fault))
  (is (typep (make-condition 'storage-condition) 'restart-state-fault))
  (is-false (typep (make-condition 'sb-sys:interactive-interrupt) 'restart-state-fault))
  (is-false (typep (make-condition 'sb-ext:timeout) 'restart-state-fault)))

(test a-restored-minter-never-returns-a-saved-id
  ;; RV-085 F-5: the generator offers every saved id before a fresh one
  (let* ((state (saved-state-of))
         (offered (append (saved-state-ids state) (list "fresh22")))
         (minter (restored-minter state :generate (lambda () (pop offered)))))
    (is (string= "fresh22" (funcall minter)))))

(test a-minter-restored-from-nothing-takes-what-its-generator-gives
  (let ((minter (restored-minter nil :generate (constantly "k3m9q2x"))))
    (is (string= "k3m9q2x" (funcall minter)))))

;;; Rebuilding trees from a saved state (PHASE-02)

(defun saved-tree-form (&rest children)
  "A saved master-stack container with the given saved CHILDREN."
  (saved-tree-literal :children children))

(test a-snapshot-rebuilds-from-its-saved-state-to-an-equal-one
  ;; EX-3/EX-4: decode of encode, rebuilt through a one-to-one window mapping,
  ;; gives back every context, tree, floating list, fact and focus entry
  (let ((snapshot (varied-snapshot)))
    (multiple-value-bind (saved notes) (round-trip snapshot)
      (is (null notes) "notes: ~S" notes)
      (is (equal (mapcar #'context-scalars (snapshot-contexts snapshot))
                 (mapcar #'context-scalars (saved-state-contexts saved)))
          "the context scalars differ")
      (loop for live in (snapshot-contexts snapshot)
            for saved-context in (saved-state-contexts saved)
            do (multiple-value-bind (tree floating changed-p rebuild-notes)
                   (rebuild-context saved-context (snapshot-window-alist snapshot))
                 (is (tree-equal-p (only-tree live) tree)
                     "context ~A: the trees differ in value" (live-context-id live))
                 (is (equal (detailed-tree-form (only-tree live))
                            (detailed-tree-form tree))
                     "context ~A: ids, rules, params, weights, marks or widths differ"
                     (live-context-id live))
                 (is (equal (mapcar #'detailed-child-form
                                    (only-floating live))
                            (mapcar #'detailed-child-form floating))
                     "context ~A: the floating lists differ" (live-context-id live))
                 (is-false changed-p "context ~A: the rebuild reports a change"
                           (live-context-id live))
                 (is (null rebuild-notes) "notes: ~S" rebuild-notes)))
      (is (equal (window-facts-forms (mapcar #'cdr (snapshot-windows snapshot)))
                 (window-facts-forms (saved-state-windows saved)))
          "the window facts differ")
      (is (equal (loop for (context-id nil window) in (snapshot-focus snapshot)
                       collect (cons context-id
                                     (window-facts-identifier
                                      (cdr (assoc window (snapshot-windows snapshot))))))
                 (saved-state-focus saved))
          "the focus differs"))))

(test a-rule-that-resolves-to-nothing-falls-back-to-the-default-and-is-noted
  (let ((*default-rule* 'overlay)
        (windows '(("a" . a) ("b" . b))))
    (flet ((rebuilt (rule)
             (tree-from-saved (saved-tree-literal
                               :id "p7w4n8d" :rule rule
                               :children (list (saved-child-literal "a")
                                               (saved-child-literal "b")))
                              #'resolve-saved-rule (window-resolver windows))))
      (loop for (description rule) in '(("a missing package" ("NO-SUCH-PACKAGE" "SHARE-H"))
                                        ("a missing symbol" ("ORRERY.MODEL" "NO-SUCH-RULE")))
            do (multiple-value-bind (tree notes changed-p) (rebuilt rule)
                 (is (eq 'overlay (container-rule tree)) "~A: not the default" description)
                 (is-tree '(overlay () a b) tree)
                 (is (equal "p7w4n8d" (container-id tree)))
                 (is-true changed-p "~A: no change reported" description)
                 (is (note-mentions-p "p7w4n8d" notes)
                     "~A: notes ~S do not name the container" description notes)
                 (is (note-mentions-p (second rule) notes)
                     "~A: notes ~S do not name the rule" description notes)))
      (multiple-value-bind (tree notes changed-p) (rebuilt nil)
        (is (eq 'overlay (container-rule tree)) "a nil rule: not the default")
        (is-tree '(overlay () a b) tree)
        (is-true changed-p "a nil rule: no change reported")
        (is (not (null notes)) "a nil rule: not noted")))))

(test a-rule-that-resolves-is-kept-without-a-note
  ;; the control for the fallback: the default is not what a resolved rule gets
  (let ((*default-rule* 'overlay))
    (multiple-value-bind (tree notes changed-p)
        (tree-from-saved (saved-tree-form (saved-child-literal "a"))
                         #'resolve-saved-rule (window-resolver '(("a" . a))))
      (is (eq 'master-stack (container-rule tree)))
      (is (null notes))
      (is-false changed-p))))

;; DEC-507: a root takes the default, root-only or not; below it, a floating
;; entry included, a root-only default gives way to the share along its axis
(test an-unresolved-rule-takes-the-default-only-where-it-may-stand
  (flet ((lost (id &rest children)
           (saved-tree-literal :id id :rule '("ORRERY.MODEL" "NO-SUCH-RULE")
                               :params (list :tabbed (list :bar-height 7))
                               :children children))
         (check (container id rule notes)
           (is (eq rule (container-rule container)) "~A under ~S" id *default-rule*)
           (is (equal '(:tabbed (:bar-height 7)) (container-params container))
               "~A: params ~S" id (container-params container))
           (is (some (lambda (note)
                       (and (search id note)
                            (search (format nil "rule ~A" rule) note :test #'char-equal)))
                     notes)
               "~A: no note names ~S: ~S" id rule notes)))
    (with-rules ((pile :axis :vertical :root-only-p t))
      (loop for (default at-root below) in `((run-h run-h share-h)
                                             (,pile ,pile share-v)
                                             (tabbed tabbed tabbed))
            do (let ((*default-rule* default)
                     (resolve-window (window-resolver '(("a" . a) ("b" . b)))))
                 (multiple-value-bind (tree notes)
                     (tree-from-saved (lost "r1" (saved-child-literal
                                                  (lost "n1" (saved-child-literal "a"))))
                                      #'resolve-saved-rule resolve-window)
                   (check tree "r1" at-root notes)
                   (check (child-item (first (container-children tree))) "n1" below notes))
                 (multiple-value-bind (floating notes)
                     (floating-from-saved
                      (list (floating-literal (lost "f1" (saved-child-literal "b"))))
                      #'resolve-saved-rule resolve-window)
                   (check (child-item (first floating)) "f1" below notes)))))))

(defun strip-with-saved-column-rule (rule)
  "TREE-FROM-SAVED's values for a strip of a and b whose saved :column-rule is
RULE, a saved rule."
  (tree-from-saved
   (saved-tree-literal
    :id "p7w4n8d" :rule '("ORRERY.MODEL" "RUN-H")
    :params (list :run-h (list :column-rule rule :width 1/3))
    :children (list (saved-child-literal "a") (saved-child-literal "b")))
   #'resolve-saved-rule (window-resolver '(("a" . a) ("b" . b)))))

(defparameter *vanished-rules*
  '(("a missing symbol" (:rule "ORRERY.MODEL" . "NO-SUCH-RULE") "NO-SUCH-RULE")
    ("a missing package" (:rule "NO-SUCH-PACKAGE" . "TABBED") "TABBED"))
  "Saved rules that resolve to nothing: (DESCRIPTION SAVED-RULE RULE-NAME).")

(test a-saved-rule-that-does-not-resolve-is-dropped-with-a-note
  ;; rejects: keeping the param, dropping the rest of the entry, or no change
  (loop for (description rule rule-name) in *vanished-rules*
        do (multiple-value-bind (tree notes changed-p)
               (strip-with-saved-column-rule rule)
             (is (eq 'run-h (container-rule tree))
                 "~A: the strip's own rule was lost" description)
             (is (equal '(:run-h (:width 1/3)) (container-params tree))
                 "~A: params ~S" description (container-params tree))
             (is-true changed-p "~A: no change reported" description)
             (is (note-mentions-p "column-rule" notes)
                 "~A: notes ~S do not name the param" description notes)
             (is (note-mentions-p rule-name notes)
                 "~A: notes ~S do not name the rule" description notes))))

(test a-vanished-column-rule-follows-the-default
  (with-column-rule ('tabbed)
    (loop for (description rule) in *vanished-rules*
          do (let ((tree (strip-with-saved-column-rule rule)))
               (is (equal '(run-h (:width 1/3) (tabbed () a x) b)
                          (tree-form
                           (tree-insert tree 'x '(:beside a :bottom))))
                   "~A" description)))))

(test a-leaf-that-resolves-to-no-window-is-dropped-and-the-rest-stands
  (let ((windows '(("a" . a) ("b" . b))))
    (multiple-value-bind (tree notes changed-p)
        (tree-from-saved (saved-tree-form (saved-child-literal "a")
                                          (saved-child-literal "unknown")
                                          (saved-child-literal "b"))
                         #'resolve-saved-rule (window-resolver windows))
      (is-tree '(master-stack () a b) tree)
      (is-true changed-p)
      (is (null notes) "a closed window is normal, not noted: ~S" notes))))

(test a-gone-leaf-is-dropped-and-the-rest-stands
  (multiple-value-bind (tree notes changed-p)
      (tree-from-saved (saved-tree-form
                        (saved-child-literal "a")
                        (saved-child-literal :gone)
                        (saved-child-literal
                         (saved-tree-literal
                          :id "h5t2v6c"
                          :children (list (saved-child-literal :gone)
                                          (saved-child-literal "b")))
                         :weight 2))
                       #'resolve-saved-rule (window-resolver '(("a" . a) ("b" . b))))
    (is-tree '(master-stack () a ((master-stack () b) 2)) tree)
    (is-true changed-p)
    (is (null notes))))

(test a-tree-whose-leaves-all-resolve-reports-no-change
  (multiple-value-bind (tree notes changed-p)
      (tree-from-saved (saved-tree-form
                        (saved-child-literal "a")
                        (saved-child-literal "b" :weight 2
                                             :marks '(:maximized :on)))
                       #'resolve-saved-rule (window-resolver '(("a" . a) ("b" . b))))
    (is (equal '(master-stack () a (b 2)) (tree-form tree)))
    (is (equal '(:maximized :on) (child-marks (second (container-children tree)))))
    (is (null notes))
    (is-false changed-p)))

(test a-floating-entry-with-no-window-is-dropped-and-the-rest-stands
  (let ((resolve-window (window-resolver '(("f" . f) ("g" . g)))))
    (multiple-value-bind (children notes changed-p)
        (floating-from-saved (list (floating-literal "f")
                                   (floating-literal "unknown" :weight 2)
                                   (floating-literal "g" :weight 3/2 :marks '(:maximized :on)
                                                         :box '(0 0 1 1)))
                             #'resolve-saved-rule resolve-window)
      (is (equal `((f 1 () ,*float-box*) (g 3/2 (:maximized :on) (0 0 1 1)))
                 (loop for child in children
                       collect (list (child-item child) (child-weight child)
                                     (child-marks child) (rect-form (child-box child))))))
      (is (null notes))
      (is-true changed-p))
    (multiple-value-bind (children notes changed-p)
        (floating-from-saved (list (floating-literal "f")) #'resolve-saved-rule resolve-window)
      (declare (ignore notes))
      (is (equal '(f) (mapcar #'child-item children)))
      (is-false changed-p "nothing was dropped"))))

(test rebuilding-does-not-normalise
  ;; a one-child transparent container stays: normalising is the caller's, and
  ;; only when the rebuild reports a change
  (multiple-value-bind (tree notes changed-p)
      (tree-from-saved
       (saved-tree-form
        (saved-child-literal "a")
        (saved-child-literal
         (saved-tree-literal
          :id "h5t2v6c" :rule '("ORRERY.MODEL" "SHARE-H")
          :children (list (saved-child-literal "b")))))
       #'resolve-saved-rule (window-resolver '(("a" . a) ("b" . b))))
    (is-tree '(master-stack () a (share-h () b)) tree)
    (is (null notes))
    (is-false changed-p)))

(defun closed-leaf-rebuild (form)
  "FORM, a tree-of literal with a window g that has no facts, encoded, decoded
and rebuilt: (values original rebuilt changed-p saved-tree). The original is
the snapshot's tree."
  (let ((snapshot (snapshot-of :contexts (list (list :tree form))
                               :without-facts '(g))))
    (multiple-value-bind (saved notes problem) (round-trip snapshot)
      (declare (ignore notes))
      (is (not (null saved)) "the text did not decode: ~A" problem)
      (multiple-value-bind (tree rebuild-notes changed-p)
          (tree-from-saved (saved-tree-of saved) #'resolve-saved-rule
                           (window-resolver (snapshot-window-alist snapshot)))
        (declare (ignore rebuild-notes))
        (values (only-tree (first (snapshot-contexts snapshot)))
                tree changed-p (saved-tree-of saved))))))

(test a-closed-leaf-in-a-container-leaves-what-tree-remove-windows-leaves
  ;; RV-074 F-14. The encoder keeps the share-h container whole, with :gone in
  ;; the closed window's place, so the rebuild drops a leaf and reports it, and
  ;; the caller normalises. An encoder that omitted the closed leaf and wrote
  ;; the one-child container unnormalised fails here twice: the saved container
  ;; would hold one child, not two with :gone, and the rebuild would drop
  ;; nothing, so changed-p would be false and the caller would not normalise.
  ;; (The root never collapses, so the tree check alone cannot tell; the
  ;; nested test below shows the collapse.)
  (multiple-value-bind (original rebuilt changed-p saved-tree)
      (closed-leaf-rebuild '(share-h (:ratio 3/5) a g))
    (is (equal '((1 () nil "a") (1 () nil :gone)) (fifth saved-tree))
        "the container was not written whole: ~S" (fifth saved-tree))
    (is-true changed-p)
    (let ((expected (tree-remove-windows original (list 'g)))
          (actual (normalise rebuilt)))
      (is (tree-equal-p expected actual) "the normalised rebuild differs")
      (is (equal '(share-h (:ratio 3/5) a) (tree-form actual)))
      (is (equal (container-id original) (container-id actual))))))

(test a-closed-leaf-that-leaves-a-nested-container-with-one-child-collapses
  ;; the same, where normalising has something to collapse: the nested share-h
  ;; is left with one child, and only the rebuild's change flag tells the
  ;; caller to normalise
  (multiple-value-bind (original rebuilt changed-p)
      (closed-leaf-rebuild '(master-stack () x (share-h (:ratio 3/5) a g)))
    (is-true changed-p)
    (let ((expected (tree-remove-windows original (list 'g)))
          (actual (normalise rebuilt)))
      (is (tree-equal-p expected actual))
      (is (equal '(master-stack () x a) (tree-form actual))))))

;;; A held window (SL-052): in the snapshot and its events, not in the file

(defun held-snapshot ()
  "A snapshot with a tiled window A and a window H pending a hold."
  (snapshot-of :contexts '((:tree (share-h () a)))
               :windows '((h :pending-hold-p t))
               :focus '((0 . a))))

(test a-held-window-is-in-the-snapshot-and-its-events-but-not-in-the-file
  (let ((snapshot (held-snapshot)))
    (is (equal '("wh" "wa")
               (mapcar (lambda (window) (getf window :id))
                       (getf (rest (first (change-events nil snapshot)))
                             :windows)))
        "the events do not list the held window")
    (is (equal '(a) (mapcar #'car (saved-windows snapshot))))
    (is (equal '("a") (mapcar #'window-facts-identifier
                              (saved-state-windows (round-trip snapshot))))
        "the file holds the held window")))

(test a-change-only-to-a-held-window-is-published-but-not-saved
  (let ((base (held-snapshot)))
    (loop for (fact value) in '((:attributes (("role" . "notes")))
                                (:title "another title")
                                (:app-id "another app"))
          for changed = (with-event-window base 'h fact value)
          do (is-true (same-saved-state-p base changed)
                      "~A: the saved state differs" fact)
             (is-true (same-saved-state-p changed base)
                      "~A: the saved state differs the other way" fact)
             (is-false (snapshot-equal base changed) "~A: equal" fact)
             (is-false (snapshot-equal changed base)
                       "~A: equal the other way" fact))))

(test a-holds-end-is-both-published-and-saved
  (let ((base (held-snapshot)))
    (is-snapshots-unequal base "the hold's end"
                          (with-event-window base 'h :pending-hold-p nil))))

;;; Comparing snapshots (PHASE-02)

(defun is-snapshots-unequal (base description changed)
  "Check that CHANGED, an edit of BASE, is not equal to BASE, either way round,
under SNAPSHOT-EQUAL and SAME-SAVED-STATE-P. CHANGED must be made from BASE
itself: a second snapshot-of would hold new trees, unequal for that reason alone."
  (is-false (snapshot-equal base changed) "~A: equal" description)
  (is-false (snapshot-equal changed base) "~A: equal the other way" description)
  (is-false (same-saved-state-p base changed) "~A: same saved state" description)
  (is-false (same-saved-state-p changed base)
            "~A: same saved state the other way" description))

(test snapshots-that-differ-only-in-identity-are-equal
  ;; rejects: comparing strings or facts with EQ, or rebuilding a list making
  ;; two snapshots unequal
  (let* ((base (comparison-snapshot))
         (copy (fresh-copy base)))
    (is-true (snapshot-equal base base))
    (is-true (snapshot-equal base copy))
    (is-true (snapshot-equal copy base))
    (is-true (same-saved-state-p base copy))
    (is-true (same-saved-state-p copy base))))

(test snapshots-differing-in-the-case-of-an-id-are-unequal
  (let ((base (comparison-snapshot)))
    (is-snapshots-unequal base "first context id"
                          (with-first-context base :id "CTXA"))
    (is-snapshots-unequal base "first window identifier"
                          (with-first-window-facts base :identifier "A"))))

(test copies-of-a-tree-and-a-floating-list-are-equal-in-value
  ;; trees and floating lists compare with EQ: value equality is not enough,
  ;; since sharing is how the saver knows nothing changed
  (let* ((base (comparison-snapshot))
         (context (first (snapshot-contexts base)))
         (tree (only-tree context))
         (floating (only-floating context))
         (changes (tree-and-floating-changes base))
         (tree-change (second (first changes)))
         (floating-change (second (second changes)))
         (copied (only-tree (first (snapshot-contexts tree-change))))
         (copied-floating
           (only-floating (first (snapshot-contexts floating-change)))))
    (is (not (eq tree copied)) "the tree copy is the same object")
    (is (tree-equal-p tree copied) "the copied tree is not the same value")
    (is (and (not (eq floating copied-floating))
             (= (length floating) (length copied-floating))
             (every #'eq floating copied-floating))
        "the floating list's entries are not pairwise EQ")))

(test snapshots-differing-in-an-unsaved-fact-are-unequal-but-encode-the-same
  (let* ((base (comparison-snapshot))
         (text (encode-snapshot base)))
    (loop for (description changed) in (unsaved-changes base)
          do (is-false (snapshot-equal base changed) "~A: equal" description)
             (is-false (snapshot-equal changed base) "~A: equal the other way" description)
             (is-true (same-saved-state-p base changed)
                      "~A: the saved state differs" description)
             (is-true (same-saved-state-p changed base)
                      "~A: the saved state differs the other way" description)
             (is (equal text (encode-snapshot changed))
                 "~A: the encoded text differs" description))))

(test snapshots-differing-in-a-saved-fact-are-unequal-under-both-equalities
  (let ((base (comparison-snapshot)))
    (loop for (description changed) in (saved-changes base)
          do (multiple-value-bind (saved notes problem) (round-trip changed)
               (declare (ignore notes))
               (is-true saved "~A: the changed snapshot does not decode: ~A"
                        description problem))
             (is-snapshots-unequal base description changed))))

(test snapshots-rebuilt-unchanged-keep-their-new-facts
  (let* ((base (comparison-snapshot))
         (base-facts (cdr (first (snapshot-windows base)))))
    (loop for (description rebuilt)
            in (list (list "snapshot-with" (snapshot-with base))
                     (list "with-first-context" (with-first-context base))
                     (list "with-first-window-facts" (with-first-window-facts base))
                     (list "fresh-copy" (fresh-copy base)))
          do (is-true (snapshot-equal base rebuilt) "~A: not equal" description)
             (is-true (snapshot-equal rebuilt base)
                      "~A: not equal the other way" description)
             (let ((facts (cdr (first (snapshot-windows rebuilt)))))
               (is (equal (live-window-facts-title base-facts)
                          (live-window-facts-title facts))
                   "~A: the title is not the base's" description)
               (is (equal (live-window-facts-app-id base-facts)
                          (live-window-facts-app-id facts))
                   "~A: the app id is not the base's" description))
             (is (equal (snapshot-keyboard base) (snapshot-keyboard rebuilt))
                 "~A: the keyboard is not the base's" description)
             (is (equal (snapshot-run base) (snapshot-run rebuilt))
                 "~A: the run is not the base's" description))))

(test keyboard-fact-honours-locked-then-layer-then-the-window
  (let* ((a 'a)
         (b 'b)
         (windows (list (cons a (window-facts-of a nil))
                        (cons b (window-facts-of b nil))))
         (cases
           (list
            (list "nothing special" a "ctxa" nil nil a nil nil)
            (list "exclusive" a "ctxa" :exclusive nil nil t nil)
            (list "non-exclusive" a "ctxa" :non-exclusive nil nil t nil)
            (list "locked" a "ctxa" nil t nil nil t)
            (list "locked and exclusive" a "ctxa" :exclusive t nil nil t)
            (list "locked and non-exclusive" a "ctxa" :non-exclusive t nil nil t)
            (list "focused window not among the windows" 'c "ctxa" nil nil nil nil nil)
            (list "no focused window" nil "ctxa" nil nil nil nil nil)
            (list "no context id, ordinary" a nil nil nil a nil nil)
            (list "no context id, layer" a nil :exclusive nil nil t nil)
            (list "no context id, locked" a nil nil t nil nil t))))
    (loop for (description window context layer-focus locked-p
                 expected-window expected-layer expected-locked) in cases
          do (let ((expected (keyboard-literal :window expected-window
                                               :context context
                                               :layer expected-layer
                                               :locked expected-locked))
                   (actual (keyboard-fact window context windows
                                          :locked-p locked-p
                                          :layer-focus layer-focus)))
               (is (equal expected actual)
                   "~A: expected ~S, got ~S" description expected actual)))))

(test decoded-windows-are-plain-window-facts
  (multiple-value-bind (saved notes problem) (round-trip (comparison-snapshot))
    (declare (ignore notes))
    (is-true saved "the snapshot does not decode: ~A" problem)
    (dolist (facts (and saved (saved-state-windows saved)))
      (is (not (live-window-facts-p facts))
          "a decoded window is live-window-facts: ~S" facts)
      (is (window-facts-p facts)
          "a decoded window is not window-facts: ~S" facts))))

;;; The context's role (SL-029 PHASE-08): every saved context carries one, the
;;; sequence first and the overlays after it. A context without one reads as
;;; :SEQUENCE, the only field a saved context may leave out. A file that is
;;; sound but cannot be honoured as written is repaired by PARTITIONED-CONTEXTS,
;;; not refused.

(defun written-roles (text)
  "The roles TEXT, a saved file, writes, in order: the :ROLE of each context
form of its body, or :MISSING for a context form that lacks one. TEXT is read
back as data, as the codec reads it, not scanned for its print."
  (with-input-from-string (stream text)
    (with-standard-io-syntax
      (let ((*package* (find-package :keyword)))
        (read stream)                   ; the header form
        (loop for context in (getf (read stream) :contexts)
              collect (if (member :role context)
                          (getf context :role)
                          :missing))))))

(test a-pinned-role-survives-being-written-and-read
  (let ((snapshot (snapshot-of
                   :contexts (list (list :tree '(share-h () a))
                                   (list :role :pinned :ordinal 0
                                         :tree '(share-h () b))))))
    (multiple-value-bind (text notes) (encode-snapshot snapshot)
      (is (null notes) "notes: ~S" notes)
      (is (equal '(:sequence :pinned) (written-roles text))
          "the text does not carry one role per context: ~A" text)
      (multiple-value-bind (saved problem) (decode-restart-text text)
        (is (not (null saved)) "the text did not decode: ~A" problem)
        (when saved
          (is (equal '(:sequence :pinned)
                     (mapcar #'saved-context-role (saved-state-contexts saved)))
              "a role did not survive being written and read")
          (is (equal '(1 0)
                     (mapcar #'saved-context-ordinal (saved-state-contexts saved)))
              "the overlay's ordinal is not written as 0")
          (is (equal '("ctxa" "ctxb")
                     (mapcar #'saved-context-id (saved-state-contexts saved)))))))))

(test a-context-with-no-role-reads-as-a-sequence
  (let* ((literal (alexandria:remove-from-plist (context-literal) :role))
         (saved (decode-body (body-literal :contexts (list literal)))))
    (is (saved-state-p saved) "a context that left out its role was refused")
    (is (eq :sequence
            (saved-context-role (first (saved-state-contexts saved))))
        "a context that left out its role is not read as :SEQUENCE")))

(test a-role-that-is-not-a-keyword-is-refused
  ;; malformed, not repairable: the value is not a role at all
  (are-problems
    ("a role that is a string" (in-context :role "pinned"))
    ("a role that is a number" (in-context :role 7))))

(test a-pad-with-hidden-floats-is-a-problem
  ;; whether a pad is drawn is the current pad's own flag, so its context never
  ;; says otherwise
  (flet ((pad-body (shown)
           (in-context :role :pad :name "term" :ordinal 0 :floats-shown shown)))
    (is (saved-state-p (decode-body (pad-body t)))
        "a pad with its floats shown was refused")
    (is-problem "a pad with its floats hidden" (pad-body nil))))

(test a-pinned-contexts-ordinal-may-be-zero-but-not-negative
  ;; an overlay has no place in the sequence, so its ordinal need only be
  ;; non-negative: zero is sound (A-PINNED-ROLE-SURVIVES-BEING-WRITTEN-AND-READ)
  ;; and a negative one is malformed, not repairable
  (multiple-value-bind (saved problem)
      (decode-body (in-context :role :pinned :ordinal -1))
    (is (null saved) "a pinned context's negative ordinal was read")
    (is (and (stringp problem) (search "not a non-negative integer" problem))
        "the problem is not about a non-negative ordinal: ~S" problem)))

(test a-pinned-contexts-ordinal-may-repeat-a-sequence-contexts
  ;; ordinals are checked among sequence contexts only, since an overlay has no
  ;; place in the sequence; two sequence contexts of one ordinal stay refused
  ;; (EACH-CONTEXT-CHECK-IS-MADE)
  (let* ((body (body-literal :contexts (list (context-literal)
                                             (other-context :role :pinned
                                                            :ordinal 1))))
         (saved (decode-body body)))
    (is (saved-state-p saved) "an overlay's ordinal repeated a sequence context's")
    (is (equal '(:sequence :pinned)
               (mapcar #'saved-context-role (saved-state-contexts saved))))))

(test names-and-ids-stay-unique-across-roles
  ;; a name or an id means one context in the whole file, whatever its role
  (are-problems
    ("a name shared by a sequence and a pinned context"
     (body-literal :contexts (list (context-literal :name "mail")
                                   (other-context :role :pinned :name "mail"))))
    ("an id shared by a sequence and a pinned context"
     (body-literal :contexts (list (context-literal)
                                   (other-context :role :pinned :id "k3m9q2x"))))))

;;; Partitioning a saved file by its roles

(test partitioned-contexts-keeps-the-sequence-and-the-one-pinned-context
  (let ((contexts (saved-contexts-of
                   (context-literal :id "cx1" :ordinal 1)
                   (context-literal :id "cx2" :role :pinned :ordinal 0))))
    (multiple-value-bind (sequence pin pads notes) (partitioned-contexts contexts)
      (is (equal '("cx1") (mapcar #'saved-context-id sequence))
          "the sequence is not the sequence contexts as given")
      (is (equal "cx2" (and (saved-context-p pin) (saved-context-id pin)))
          "the first pinned context is not the one overlay kept")
      (is (eq :pinned (and (saved-context-p pin) (saved-context-role pin))))
      (is (null pads) "a file with no pads answered ~S" pads)
      (is (null notes) "a sound file was noted: ~S" notes))))

(test a-second-pinned-context-or-an-unknown-role-joins-the-sequence
  (let ((contexts (saved-contexts-of
                   (context-literal :id "cx1" :ordinal 1)
                   (context-literal :id "cx2" :role :pinned :ordinal 0)
                   (context-literal :id "cx3" :role :pinned :ordinal 0)
                   (context-literal :id "cx4" :role :scratch :ordinal 0))))
    (multiple-value-bind (sequence pin pads notes) (partitioned-contexts contexts)
      (is (equal '("cx1" "cx3" "cx4") (mapcar #'saved-context-id sequence))
          "the genuine sequence does not come first, or a demoted context is out of file order")
      (is (equal '(1 2 3) (mapcar #'saved-context-ordinal sequence))
          "a demoted context's ordinal is not a fresh one")
      (is (eq :sequence (saved-context-role (second sequence)))
          "a demoted context is not a sequence context")
      (is (eq :sequence (saved-context-role (third sequence)))
          "a demoted context is not a sequence context")
      (is (equal "cx2" (and (saved-context-p pin) (saved-context-id pin)))
          "the overlay kept is not the first pinned context")
      (is (null pads) "a file with no :pad contexts answered ~S" pads)
      (is (= 2 (length notes)) "one note per demoted context: ~S" notes)
      (is (note-mentions-p "cx3" notes) "notes: ~S" notes)
      (is (note-mentions-p "cx4" notes) "notes: ~S" notes)
      (is (not (note-mentions-p "cx1" notes)) "notes: ~S" notes)
      (is (not (note-mentions-p "cx2" notes))
          "the kept overlay was noted: ~S" notes)))
  ;; a demoted context's ordinal is the greatest sequence one plus one, and on
  ;; from there, whatever the saved ordinals were
  (multiple-value-bind (sequence pin pads notes)
      (partitioned-contexts
       (saved-contexts-of (context-literal :id "cy1" :ordinal 2)
                          (context-literal :id "cy2" :ordinal 5)
                          (context-literal :id "cy3" :role :pinned :ordinal 0)
                          (context-literal :id "cy4" :role :pinned :ordinal 0)))
    (is (equal '("cy1" "cy2" "cy4") (mapcar #'saved-context-id sequence)))
    (is (equal '(2 5 6) (mapcar #'saved-context-ordinal sequence))
        "a demoted context's ordinal is not the greatest sequence ordinal plus one")
    (is (equal "cy3" (and (saved-context-p pin) (saved-context-id pin)))
        "the second pinned context was kept as the overlay")
    (is (null pads) "a file with no :pad contexts answered ~S" pads)
    (is (= 1 (length notes)) "notes: ~S" notes)))

(test a-file-of-only-a-pinned-context-has-no-sequence
  (multiple-value-bind (sequence pin pads notes)
      (partitioned-contexts
       (saved-contexts-of (context-literal :id "cx1" :role :pinned :ordinal 0)))
    (is (null sequence) "a file of only a pinned context answered a sequence")
    (is (equal "cx1" (and (saved-context-p pin) (saved-context-id pin))))
    (is (null pads) "a file with no :pad contexts answered ~S" pads)
    (is (null notes))))

(test partitioned-contexts-does-not-change-its-input
  (let* ((contexts (saved-contexts-of
                    (context-literal :id "cx1" :ordinal 1)
                    (context-literal :id "cx2" :role :pinned :ordinal 0)
                    (context-literal :id "cx3" :role :pinned :ordinal 0)))
         (before (mapcar #'saved-context-form contexts)))
    (multiple-value-bind (sequence pin pads notes) (partitioned-contexts contexts)
      (declare (ignore pin pads notes))
      (is (equal before (mapcar #'saved-context-form contexts))
          "the input's contexts changed")
      (is (equal '("cx1" "cx2" "cx3") (mapcar #'saved-context-id contexts))
          "the input list changed")
      (is (eq :pinned (saved-context-role (third contexts)))
          "a demoted context was written back into the input")
      (is (not (member (third sequence) contexts :test #'eq))
          "the demoted context is one of the input's, not a new one"))))

(test partitioned-contexts-keeps-every-named-pad-in-file-order
  ;; a named :pad is an overlay, kept apart from the pin, in file order
  (let ((contexts (saved-contexts-of
                   (context-literal :id "cx1" :ordinal 1)
                   (context-literal :id "cp1" :role :pad :name "term" :ordinal 0)
                   (context-literal :id "cxp" :role :pinned :ordinal 0)
                   (context-literal :id "cp2" :role :pad :name "notes" :ordinal 0))))
    (multiple-value-bind (sequence pin pads notes) (partitioned-contexts contexts)
      (is (equal '("cx1") (mapcar #'saved-context-id sequence))
          "the sequence includes a pad or the pin")
      (is (equal "cxp" (and (saved-context-p pin) (saved-context-id pin)))
          "the pin was not found by its role")
      (is (equal '("cp1" "cp2")
                 (mapcar #'saved-context-id pads))
          "the pads are not every named pad, in file order")
      (is (equal '("term" "notes")
                 (mapcar #'saved-context-name pads))
          "the pads lost their names")
      (is (null notes) "a file with named pads was noted: ~S" notes))))

(test a-pad-listed-before-the-pin-leaves-the-pin-found-by-role
  ;; a hand-edited file may list a pad before the pin: the pin is still the
  ;; :pinned context, wherever it sits
  (let ((contexts (saved-contexts-of
                   (context-literal :id "cp1" :role :pad :name "term" :ordinal 0)
                   (context-literal :id "cxp" :role :pinned :ordinal 0)
                   (context-literal :id "cx1" :ordinal 1))))
    (multiple-value-bind (sequence pin pads notes) (partitioned-contexts contexts)
      (is (equal "cxp" (and (saved-context-p pin) (saved-context-id pin)))
          "the pin is not the :pinned context")
      (is (eq :pinned (and (saved-context-p pin) (saved-context-role pin)))
          "the pin is not the :pinned context")
      (is (equal '("cp1")
                 (mapcar #'saved-context-id pads))
          "the pad before the pin did not come back as a pad")
      (is (equal '("cx1") (mapcar #'saved-context-id sequence))
          "the sequence includes the pad or the pin")
      (is (null notes) "a sound file was noted: ~S" notes))))

(test a-nameless-pad-joins-the-sequence-with-a-note
  ;; a :pad with no name (nil or "") cannot be found by name, so it is demoted
  ;; to a sequence context, keeps its tree and floats and gets a note each
  (let* ((floating-n '((1 nil (0 0 1/2 1/2) "f")))
         (tree-n (container-literal "kn2" '("n")))
         (tree-z (container-literal "kz2" '("z")))
         (contexts (saved-contexts-of
                    (context-literal :id "cx1" :ordinal 1)
                    (context-literal :id "cxn" :role :pad :name nil :ordinal 0
                                     :tree tree-n :floating floating-n)
                    (context-literal :id "cxz" :role :pad :name "" :ordinal 0
                                     :tree tree-z))))
    (multiple-value-bind (sequence pin pads notes) (partitioned-contexts contexts)
      (is (null pin) "a file with no pinned context answered a pin")
      (is (equal '("cx1" "cxn" "cxz") (mapcar #'saved-context-id sequence))
          "a nameless pad did not join the end of the sequence in file order")
      (is (equal '(1 2 3) (mapcar #'saved-context-ordinal sequence))
          "a demoted nameless pad's ordinal is not fresh")
      (is (eq :sequence (saved-context-role (second sequence)))
          "the nil-name pad is not a sequence context")
      (is (eq :sequence (saved-context-role (third sequence)))
          "the empty-name pad is not a sequence context")
      (is (equal tree-n (only-tree (second sequence)))
          "the nil-name pad lost its tree")
      (is (equal floating-n (only-floating (second sequence)))
          "the nil-name pad lost its floats")
      (is (equal tree-z (only-tree (third sequence)))
          "the empty-name pad lost its tree")
      (is (null pads) "a nameless pad was kept as a pad: ~S" pads)
      (is (= 2 (length notes)) "one note per nameless pad: ~S" notes)
      (is (note-mentions-p "cxn" notes) "notes: ~S" notes)
      (is (note-mentions-p "cxz" notes) "notes: ~S" notes)
      (is (every (lambda (note) (search "no name" note)) notes)
          "a note does not say the pad has no name: ~S" notes)
      (is (not (note-mentions-p "cx1" notes)) "notes: ~S" notes))))

(test a-second-pinned-or-unknown-role-demotes-beside-the-named-pads
  (let ((contexts (saved-contexts-of
                   (context-literal :id "cx1" :ordinal 1)
                   (context-literal :id "cp1" :role :pad :name "term" :ordinal 0)
                   (context-literal :id "cx2" :role :pinned :ordinal 0)
                   (context-literal :id "cx3" :role :pinned :ordinal 0)
                   (context-literal :id "cx4" :role :scratch :ordinal 0))))
    (multiple-value-bind (sequence pin pads notes) (partitioned-contexts contexts)
      (is (equal '("cx1" "cx3" "cx4") (mapcar #'saved-context-id sequence))
          "the genuine sequence is not first, or the demoted contexts are out of order")
      (is (equal "cx2" (and (saved-context-p pin) (saved-context-id pin)))
          "the pin is not the first pinned context")
      (is (equal '("cp1")
                 (mapcar #'saved-context-id pads))
          "the named pad beside the demoted contexts was not kept")
      (is (= 2 (length notes)) "one note per demoted context: ~S" notes)
      (is (note-mentions-p "cx3" notes) "notes: ~S" notes)
      (is (note-mentions-p "cx4" notes) "notes: ~S" notes)
      (is (not (note-mentions-p "cp1" notes)) "the named pad was noted: ~S" notes))))

(test a-demoted-overlay-shows-its-floats
  ;; it was hidden as an overlay, not as a context; the genuine sequence and the
  ;; pin keep their choice
  (multiple-value-bind (sequence pin)
      (partitioned-contexts
       (loop for (id role shown) in '(("cx1" :sequence nil) ("cx2" :pinned nil)
                                      ("cx3" :pinned nil) ("cx4" :pad nil)
                                      ("cx5" :scratch nil) ("cx6" :pinned t))
             append (saved-contexts-of
                     (context-literal :id id :role role :floats-shown shown))))
    (is (equal '(("cx1" nil) ("cx3" t) ("cx4" t) ("cx5" t) ("cx6" t))
               (mapcar (lambda (context)
                         (list (saved-context-id context)
                               (saved-context-floats-shown-p context)))
                       sequence)))
    (is-false (saved-context-floats-shown-p pin))))

(test a-demoted-overlay-keeps-its-own-style
  (let ((sequence (partitioned-contexts
                   (saved-contexts-of
                    (context-literal :id "cx1")
                    (context-literal :id "cx2" :role :scratch
                                     :style '(:title-bars t))))))
    (is (equal '(() (:title-bars t))
               (mapcar #'saved-context-style-changes sequence)))))

(test restored-pad-honours-only-a-restored-pad
  (let ((contexts (saved-contexts-of
                   (context-literal :id "cxa" :ordinal 1)
                   (context-literal :id "cxp" :role :pinned :ordinal 0)
                   (context-literal :id "cxt" :role :pad :name "term" :ordinal 0)
                   (context-literal :id "cxn" :role :pad :name nil :ordinal 0))))
    (multiple-value-bind (sequence pin pads) (partitioned-contexts contexts)
      (declare (ignore sequence pin))
      (dolist (pad (list (pad-literal :id "cxt")
                         (pad-literal :id "cxt" :shown nil :keyboard nil)))
        (is (equal (list pad nil) (multiple-value-list (restored-pad pad pads)))))
      (is (equal '(nil nil) (multiple-value-list (restored-pad nil pads)))
          "no current pad was noted")
      (loop for (description id) in '(("an unknown id" "zzzzzzz") ("a workspace" "cxa")
                                      ("the pin" "cxp") ("a nameless pad" "cxn"))
            do (multiple-value-bind (pad note) (restored-pad (pad-literal :id id) pads)
                 (is (null pad) "~A came back as the current pad" description)
                 (is (and note (search id note)) "~A: the note is ~S" description note))))))

(test the-restart-state-format-is-fourteen
  (is (= 14 +restart-state-format+))
  (with-input-from-string (stream (encode-snapshot (snapshot-of)))
    (is (= 14 (nth-value 0 (read-restart-header stream)))
        "the header the encoder writes is not format 14")))

(test the-formats-read-are-eight-to-fourteen
  ;; format 8 floats no container; 9 leaves out context style; 10 has no embed;
  ;; 11 has no saved rule in a param; 12 has no context attributes; 13 has no
  ;; window size
  (is (equal '(8 9 10 11 12 13 14)
             (remove-if-not #'restart-format-readable-p
                            (alexandria:iota 16)))))

(test a-body-of-format-13-reads-its-windows-as-of-no-known-size
  (let ((saved (decode-restart-text
                (restart-file-text (without-key :size :windows (body-literal))
                                   (header-for :format 13)))))
    (is (equal (body-literal) (and saved (saved-state-form saved))))))

(test a-body-of-format-11-reads-as-it-did
  ;; a format 11 file had no saved rule in a param; it still reads as before
  (let* ((body (body-literal
                :contexts (list (context-literal
                                 :tree (saved-tree-literal
                                        :rule '("ORRERY.MODEL" "RUN-H")
                                        :params '(:run-h (:width 1/3)))))))
         (saved (decode-restart-text
                 (restart-file-text (without-key :attributes :contexts body)
                                    (header-for :format 11)))))
    (is (restart-format-readable-p 11))
    (is (not (null saved)) "a format 11 body did not decode")
    (when saved
      (is (equal body (saved-state-form saved))))))

(test an-embed-round-trips-with-its-place
  (let ((saved (round-trip (snapshot-of
                            :contexts (list (list :tree (container
                                                         'share-h
                                                         :children
                                                         (list (child 'a)
                                                               (child (embed "ctxb" "m") 2
                                                                      '(:minimised :on) 1/2))))
                                            '(:name "home" :tree (share-v () b)))))))
    (is (equal '((1 () nil "a") (2 (:minimised :on) 1/2 (:embed "ctxb")))
               (fifth (saved-tree-of saved))))
    (is (= 1 (count "ctxb" (saved-state-ids saved) :test #'equal)) "an embed has no id")
    (multiple-value-bind (tree floating changed-p notes)
        (rebuild-context (first (saved-state-contexts saved)) '(("a" . a)))
      (declare (ignore floating))
      (is (equal '("ctxb") (mapcar #'embed-context-id (tree-embeds tree))))
      (is-false changed-p)
      (is (null notes)))))

(test a-mark-round-trips-on-a-window-a-float-and-a-container
  (let* ((snapshot (snapshot-of
                    :contexts '((:tree (share-h () (:minimised a) d
                                                (:minimised (share-v () b c)))
                                 :floating ((f 1 (:minimised :on :maximized :on)) g)))))
         (context (first (saved-state-contexts (round-trip snapshot)))))
    (multiple-value-bind (tree floating changed-p)
        (rebuild-context context (snapshot-window-alist snapshot))
      (is-false changed-p)
      (is-tree '(share-h () (:minimised a) d (:minimised (share-v () b c))) tree)
      (is (equal '((f :minimised :on :maximized :on) (g))
                 (mapcar (lambda (entry) (cons (child-item entry) (child-marks entry)))
                         floating))))))

;;; A float that holds a container

(test a-floating-container-round-trips-whole
  (let* ((snapshot (snapshot-of
                    :contexts '((:tree (share-h () a)
                                 :floating (f ((master-stack (:ratio 3/5) (b 2) (:minimised c)
                                                             (tabbed () d e))
                                               1 (:minimised :on) (1/8 1/4 1/2 1/3)))))))
         (live (only-floating (first (snapshot-contexts snapshot)))))
    (multiple-value-bind (saved notes) (round-trip snapshot)
      (is (null notes))
      (multiple-value-bind (tree floating changed-p)
          (rebuild-context (first (saved-state-contexts saved)) (snapshot-window-alist snapshot))
        (declare (ignore tree))
        (is-false changed-p)
        (is (equal (mapcar #'detailed-child-form live) (mapcar #'detailed-child-form floating)))
        (is (every #'equalp (mapcar #'child-box live) (mapcar #'child-box floating))))
      (is (subsetp (mapcar #'container-id (tree-containers (child-item (second live))))
                   (saved-state-ids saved) :test #'equal)
          "a new id could be one of the float's"))))

(test what-a-floating-container-cannot-save-is-noted-as-in-the-tiles
  (let ((form '(share-h (:ratio (a)) b c)))
    (flet ((notes (context)
             (nth-value 1 (round-trip (snapshot-of :contexts (list context))))))
      (is (= 1 (length (notes (list :floating (list (list form)))))))
      (is (equal (notes (list :tree form)) (notes (list :floating (list (list form)))))))))

(test a-floating-container-keeps-what-comes-back-of-it
  (flet ((rebuilt (item)
           (multiple-value-bind (floating notes changed-p)
               (floating-from-saved (list (floating-literal item)) #'resolve-saved-rule
                                    (window-resolver '(("a" . a) ("b" . b))))
             (is-true changed-p)
             (list (floating-list-form floating) (length notes)))))
    (is (equal '((((master-stack () a b))) 0)
               (rebuilt (saved-tree-form (saved-child-literal "a") (saved-child-literal :gone)
                                         (saved-child-literal "b") (saved-child-literal "z")))))
    (let ((*default-rule* 'share-v))
      (is (equal '((((share-v () a b))) 1)
                 (rebuilt (saved-tree-literal :rule '("ORRERY.MODEL" "NO-SUCH-RULE")
                                              :children (list (saved-child-literal "a")
                                                              (saved-child-literal "b")))))))))

;;; Context attributes (SL-048)

(defparameter *context-attributes* '(("role" . "notes") ("tags" "x" "y"))
  "An extension record: one string and one list value.")

(defun body-from-text (text)
  "The body form TEXT, a restart-state file, holds, read as the decoder reads it."
  (with-standard-io-syntax
    (let ((*package* (find-package :keyword)))
      (with-input-from-string (stream text)
        (read stream)
        (read stream)))))

(defun without-key (key part body)
  "BODY, a body literal, with KEY taken out of every form of its PART (:CONTEXTS or
:WINDOWS), as a file from before the key holds it."
  (let ((copy (copy-list body)))
    (setf (getf copy part)
          (mapcar (lambda (form) (alexandria:remove-from-plist form key))
                  (getf body part)))
    copy))

(defun decoded-context-attributes (body &optional (format +restart-state-format+))
  "The attributes of each context of BODY, a body literal written as a file of
FORMAT and decoded, or :REFUSED."
  (let ((saved (decode-restart-text
                (restart-file-text body (header-for :format format)))))
    (if saved
        (mapcar #'saved-context-attributes (saved-state-contexts saved))
        :refused)))

(test context-attributes-participate-in-snapshot-and-saved-equality
  (let* ((base (comparison-snapshot))
         (tagged (with-first-context base :attributes *context-attributes*))
         (equal-tagged (with-first-context
                        base :attributes (copy-tree *context-attributes*))))
    (is-snapshots-unequal base "context attributes added" tagged)
    (is-true (snapshot-equal tagged equal-tagged)
             "equal records in other conses are a change")
    (is-true (same-saved-state-p tagged equal-tagged)
             "equal records in other conses are a saved change")
    (is-snapshots-unequal tagged "context attributes changed"
                          (with-first-context
                           tagged :attributes '(("role" . "other"))))
    (is-snapshots-unequal tagged "context attributes cleared"
                          (with-first-context tagged :attributes nil))))

(test an-earlier-snapshot-keeps-the-record-it-gathered
  (let* ((wm (make-test-wm))
         (context (current-context wm))
         (first-snapshot (state-snapshot wm)))
    (is-true (merge-context-attributes wm context '(("role" . "notes"))))
    (let ((second-snapshot (state-snapshot wm))
          (facts (first (snapshot-contexts first-snapshot))))
      (is (null (live-context-attributes facts))
          "a later write changed an earlier snapshot")
      (is (equal '(("role" . "notes"))
                 (live-context-attributes (first (snapshot-contexts second-snapshot)))))
      (is-false (snapshot-equal first-snapshot second-snapshot))
      (is-false (same-saved-state-p first-snapshot second-snapshot)))))

(test every-context-is-written-with-its-attributes
  (let* ((snapshot (snapshot-of
                    :contexts (list (list :attributes *context-attributes*)
                                    ()
                                    (list :role :pinned :ordinal 0
                                          :attributes '(("a" . "1"))))))
         (text (encode-snapshot snapshot)))
    (is (every (lambda (form) (member :attributes form))
               (getf (body-from-text text) :contexts))
        "a context was written without :attributes")
    (is (equal (list *context-attributes* nil '(("a" . "1")))
               (mapcar #'saved-context-attributes
                       (saved-state-contexts (round-trip snapshot)))))))

(test omitted-context-attributes-default-empty
  (let ((body (body-literal :contexts (list (context-literal)
                                            (other-context)))))
    (dolist (format '(8 9 12 13))
      (is (equal '(nil nil)
                 (decoded-context-attributes (without-key :attributes :contexts body)
                                             format))
          "format ~D: an omitted record is not empty" format))
    (is (equal '(nil nil) (decoded-context-attributes body))
        "an explicit empty record is not empty")))

(test invalid-context-attributes-refuse-restart-state
  (let ((too-many (loop for index below 33
                        collect (cons (format nil "k~D" index) "v")))
        (too-big (loop for index below 3
                       collect (cons (format nil "k~D" index)
                                     (make-list 16 :initial-element
                                                (make-string 256
                                                             :initial-element #\x))))))
    (are-problems
      ("an attribute key outside the grammar"
       (in-context :attributes '(("bad key" . "x"))))
      ("a deletion marker in a stored record"
       (in-context :attributes '(("a" . nil))))
      ("an empty list value" (in-context :attributes '(("a"))))
      ("a duplicate key" (in-context :attributes '(("a" . "1") ("a" . "2"))))
      ("more keys than a record may hold" (in-context :attributes too-many))
      ("more bytes than a record may hold" (in-context :attributes too-big))
      ("a record that is not a list" (in-context :attributes "a"))
      ("a record of non-entries" (in-context :attributes '(5)))
      ("a repeated :attributes field"
       (body-literal :contexts (list (append (context-literal)
                                             '(:attributes (("a" . "1"))))))))))

(test decoded-context-attributes-are-canonical
  (is (equal '((("a" . "1") ("b" "2" "3") ("c" . "4")))
             (decoded-context-attributes
              (in-context :attributes
                          '(("c" . "4") ("a" . "1") ("b" "2" "3"))))))
  (is (equal (list *context-attributes*)
             (decoded-context-attributes
              (in-context :attributes (reverse *context-attributes*))))))

;;; A context with a cell on another monitor, which the format has no place for

(test the-encoder-refuses-a-second-cell-and-the-format-is-still-14
  (let ((*default-rule* 'share-h)
        (wm (make-test-wm)))
    (is (= 14 +restart-state-format+))
    (is (stringp (encode-snapshot (state-snapshot wm))) "one cell each is saved")
    (let ((before (state-snapshot wm)))
      (add-monitor wm)
      (let ((snapshot (state-snapshot wm)))
        (is (not (snapshot-equal before snapshot)) "so the change is published, and refused")
        (is (search "second cell"
                    (handler-case (encode-snapshot snapshot)
                      (error (condition) (princ-to-string condition)))))))))

(test the-windows-of-a-context-are-joined-over-its-cells
  (let ((snapshot (snapshot-of
                   :contexts '((:cells ((:tree (share-h () a))
                                        (:monitor "monb" :tree (share-h () a b)))))
                   :monitors '(() (:id "monb")))))
    (is (equal '(("ctxa") ("ctxa"))
               (mapcar (lambda (window) (getf window :contexts))
                       (getf (rest (first (change-events nil snapshot))) :windows)))
        "each window names the context once, on whichever monitors it is")
    (is (equal '(a b)
               (orrery.model::context-windows (first (snapshot-contexts snapshot))))
        "joined, each once")))

(test the-file-of-one-monitor-is-format-14-byte-for-byte
  (is (equal "(:ORRERY-RESTART-STATE :FORMAT 14 :SESSION (38 1042 1796629000 512000000))
(:CONTEXTS ((:ID \"ctxa\" :ROLE :SEQUENCE :ORDINAL 1 :NAME COMMON-LISP:NIL :POLICY COMMON-LISP:NIL :VISITED COMMON-LISP:T :FLOATS-SHOWN COMMON-LISP:T :STYLE COMMON-LISP:NIL :ATTRIBUTES COMMON-LISP:NIL :TREE (:CONTAINER \"222\" (\"ORRERY.MODEL\" \"SHARE-H\") COMMON-LISP:NIL ((1 COMMON-LISP:NIL COMMON-LISP:NIL \"a\"))) :FLOATING ((1 COMMON-LISP:NIL (1/4 1/4 1/2 1/2) \"f\")))) :WINDOWS ((:IDENTIFIER \"a\" :ID \"wa\" :BOX COMMON-LISP:NIL :SIZE (0 0) :ATTRIBUTES COMMON-LISP:NIL :FULLSCREEN-REQUESTED COMMON-LISP:NIL :MAXIMIZE-REQUESTED COMMON-LISP:NIL) (:IDENTIFIER \"f\" :ID \"wf\" :BOX COMMON-LISP:NIL :SIZE (0 0) :ATTRIBUTES COMMON-LISP:NIL :FULLSCREEN-REQUESTED COMMON-LISP:NIL :MAXIMIZE-REQUESTED COMMON-LISP:NIL)) :FOCUS COMMON-LISP:NIL :PAD (:ID \"k3m9q2x\" :SHOWN COMMON-LISP:T :KEYBOARD COMMON-LISP:T))
"
             (encode-snapshot (snapshot-of :contexts '((:tree (share-h () a) :floating (f)))
                                           :pad (pad-literal))))))

(test a-decoded-file-has-one-monitor-and-a-cell-for-each-context-that-name-none
  (let ((saved (round-trip (snapshot-of :pad (pad-literal)
                                        :monitors (list (list :description "Near"
                                                              :connector "DP-1"
                                                              :pad (pad-literal)))))))
    (destructuring-bind (monitor) (saved-state-monitors saved)
      (is (null (monitor-facts-id monitor)))
      (is (null (monitor-facts-connector monitor)))
      (is (equal (pad-literal) (monitor-facts-pad monitor))))
    (is (null (cell-facts-monitor (only-cell (first (saved-state-contexts saved))))))))

(test the-file-holds-the-pad-of-the-focused-monitor
  (let ((saved (round-trip
                (snapshot-of :monitors (list (list :id "monb" :connected-p nil
                                                   :pad (pad-literal :shown nil))
                                             (list :pad (pad-literal)))))))
    (is (equal (pad-literal) (only-pad saved)))))

;;; The monitor in a snapshot's focus, and a context's last monitor

(test a-focus-entry-or-last-monitor-on-another-monitor-is-another-saved-state
  (let ((base (snapshot-of :contexts '((:tree (share-h () a) :last-monitor "mona"))
                           :focus '((0 . a)))))
    (loop for (description changed)
            in (list (list "the monitor of a focus entry"
                           (snapshot-with base :focus (list (list "ctxa" "monb" 'a))))
                     (list "a context's last monitor"
                           (with-first-context base :last-monitor "monb")))
          do (is-snapshots-unequal base description changed))))

(test a-demoted-context-keeps-its-last-monitor
  (let* ((contexts (list (make-saved-context :id "k3m9q2x" :role :pinned)
                         (make-saved-context :id "b8r5y3z" :role :pinned
                                             :last-monitor "q4hd9tz")))
         (sequence (partitioned-contexts contexts)))
    (is (equal '("q4hd9tz") (mapcar #'context-facts-last-monitor sequence)))))

;;; The checked-in files of the old formats

(test the-encoder-writes-the-checked-in-format-14-file
  ;; byte for byte: a file that differs is one an older build may not read
  (is (string= (restart-file-fixture "format-14") (encode-snapshot (golden-snapshot)))))

(test the-checked-in-old-files-are-read
  (loop for (name pad-context) in '(("format-14" "k3m9q2x") ("format-8" "k3m9q2x"))
        do (multiple-value-bind (saved problem) (decode-restart-text (restart-file-fixture name))
             (is (null problem) "~A: ~A" name problem)
             (when saved
               (is (equal pad-context (getf (only-pad saved) :id)) "~A" name)
               (is (equal '(("k3m9q2x" . "p") ("ctxa" . "a")) (saved-state-focus saved))
                   "~A" name)))))

;;; A body that names its monitors: the round trip

(defun monitors-snapshot (&key without-facts)
  "A snapshot of two monitors, the second hosted by the first, holding ctxa: guests (a
window and an embed), a displacement with a tiled and a floating window on the second, an
embed with its monitor, a last monitor and a pad each. WITHOUT-FACTS as for SNAPSHOT-OF."
  (let ((gone (stamped '(share-h () b) (alphabet-minter)))
        (reminder (embed "ctxb" "q4hd9tz")))
    (snapshot-of
     :monitors (list (list :id "k7m2xpa" :description "Dell U2723" :connector "DP-1"
                           :pad (pad-literal :id "ctxc" :shown nil :keyboard nil))
                     (list :id "q4hd9tz" :connector "DP-3" :held "ctxa" :host "k7m2xpa"
                           :pad (pad-literal :id "ctxd")))
     :contexts
     (list (list :name "mail" :last-monitor "q4hd9tz"
                 :cells (list (list :monitor "k7m2xpa"
                                    :tree (container 'share-h
                                                     :children (list (child 'a) (child 'b)
                                                                     (child reminder)))
                                    :floating '(f)
                                    :guests (list (guest 'b '("q4hd9tz"))
                                                  (guest reminder '("q4hd9tz" "k7m2xpa"))))
                              (list :monitor "q4hd9tz" :tree '(share-h ())
                                    :displacement
                                    (displacement gone (list (child 'g 1 nil nil
                                                                    (apply #'rect *float-box*)))))))
           (list :name "home"
                 :cells (list (list :monitor "k7m2xpa" :tree '(share-v () c))
                              (list :monitor "q4hd9tz" :tree '(share-v ()))))
           (list :name "term" :role :pad :ordinal 0
                 :cells (list (list :monitor "k7m2xpa" :tree '(share-h () p))
                              (list :monitor "q4hd9tz" :tree '(share-h ())))))
     :windows '((a) (b) (g))
     :focus '((0 a "k7m2xpa") (1 c "q4hd9tz"))
     :without-facts without-facts)))

(defun decode-printed (body)
  "BODY printed, read as the codec reads it and decoded as a body of the first format that
names monitors: (values saved-state problem)."
  (with-input-from-string (stream (with-output-to-string (out)
                                    (orrery.model::print-restart-form body out)))
    (multiple-value-bind (read problem) (orrery.model::read-restart-form stream "body")
      (is (null problem) "not read back: ~A" problem)
      (decode-monitors-body read +monitors-format+))))

(defun rebuilt-tree (saved-tree windows)
  "SAVED-TREE rebuilt, WINDOWS an (identifier . window) alist, as a detailed form."
  (detailed-tree-form
   (tree-from-saved saved-tree #'resolve-saved-rule (window-resolver windows)
                    :embed-monitor "q4hd9tz")))

(defun rebuilt-floats (saved-floating windows)
  (mapcar #'detailed-child-form
          (floating-from-saved saved-floating #'resolve-saved-rule (window-resolver windows))))

(test a-snapshot-of-two-monitors-comes-back-through-the-body
  (let* ((snapshot (monitors-snapshot))
         (windows (snapshot-window-alist snapshot)))
    (multiple-value-bind (body notes) (monitors-body snapshot)
      (is (null notes) "notes: ~S" notes)
      (multiple-value-bind (saved problem) (decode-printed body)
        (is (null problem) "~A" problem)
        (is (= 3 (length (saved-state-contexts saved))) "three contexts")
        (is (= 2 (length (saved-state-monitors saved))) "two monitors")
        (when (saved-state-contexts saved)
          (is (every #'orrery.model::monitor-facts-equal-p
                     (snapshot-monitors snapshot) (saved-state-monitors saved))
              "the monitors differ: ~S" (saved-state-monitors saved))
          (is (equal (mapcar #'context-scalars (snapshot-contexts snapshot))
                     (mapcar #'context-scalars (saved-state-contexts saved))))
          (is (equal '("q4hd9tz" nil nil)
                     (mapcar #'context-facts-last-monitor (saved-state-contexts saved))))
          (loop for live in (snapshot-contexts snapshot)
                for context in (saved-state-contexts saved)
                do (loop for cell in (live-context-cells live)
                         for back in (saved-context-cells context)
                         do (is (equal (cell-facts-monitor cell) (cell-facts-monitor back)))
                            (is (equal (detailed-tree-form (cell-facts-tree cell))
                                       (rebuilt-tree (cell-facts-tree back) windows)))
                            (is (equal (mapcar #'detailed-child-form (cell-facts-floating cell))
                                       (rebuilt-floats (cell-facts-floating back) windows)))))
          (destructuring-bind (first second)
              (saved-context-cells (first (saved-state-contexts saved)))
            (is (equal '(:embed "ctxb" "q4hd9tz")
                       (fourth (third (fifth (cell-facts-tree first)))))
                "an embed names its monitor")
            (is (equal '(("b" "q4hd9tz") ((:embed "ctxb" "q4hd9tz") "q4hd9tz" "k7m2xpa"))
                       (cell-facts-guests first)))
            (is (null (cell-facts-displacement first)))
            (let ((displaced (cell-facts-displacement second))
                  (live (cell-facts-displacement
                         (second (live-context-cells (first (snapshot-contexts snapshot)))))))
              (is (equal (detailed-tree-form (orrery.model::displacement-tree live))
                         (rebuilt-tree (getf displaced :tree) windows)))
              (is (equal (mapcar #'detailed-child-form (orrery.model::displacement-floating live))
                         (rebuilt-floats (getf displaced :floating) windows)))))
          (is (equal (window-facts-forms (mapcar #'cdr (snapshot-windows snapshot)))
                     (window-facts-forms (saved-state-windows saved))))
          (is (equal '(("ctxa" "k7m2xpa" "a") ("ctxb" "q4hd9tz" "c"))
                     (saved-state-focus saved))))))))

(test a-window-with-no-identifier-is-left-out-of-guests-and-displacements
  (multiple-value-bind (body) (monitors-body (monitors-snapshot :without-facts '(b g)))
    (destructuring-bind (first second) (getf (first (getf body :contexts)) :cells)
      (is (equal '(((:embed "ctxb" "q4hd9tz") "q4hd9tz" "k7m2xpa")) (getf first :guests)))
      (is (equal '(:gone)
                 (mapcar #'fourth (fifth (getf (getf second :displaced) :tree)))))
      (is (null (getf (getf second :displaced) :floating))))))

(test what-a-displacement-cannot-save-is-noted
  (let* ((odd (stamped '(share-h (:ratio (a)) b) (alphabet-minter)))
         (snapshot (snapshot-of
                    :contexts (list (list :cells
                                          (list (list :monitor "k7m2xpa"
                                                      :displacement (displacement odd '()))))))))
    (multiple-value-bind (body notes) (monitors-body snapshot)
      (declare (ignore body))
      (is (= 1 (length notes)) "notes: ~S" notes))))

;;; A body that names its monitors: what is refused

(defun is-body-refused (description fragment body &optional (format +monitors-format+))
  "Check that BODY, a literal, is refused with a reason holding FRAGMENT."
  (multiple-value-bind (saved problem) (decode-monitors-body body format)
    (is (null saved) "~A: decoded" description)
    (is (and (stringp problem) (search fragment problem))
        "~A: the problem is ~S, expected ~S" description problem fragment)))

(defun is-body-accepted (description body)
  (multiple-value-bind (saved problem) (decode-monitors-body body +monitors-format+)
    (is (null problem) "~A: ~A" description problem)
    (is (not (null saved)) "~A: not decoded" description)))

(defun are-bodies-refused (rows)
  "IS-BODY-REFUSED for each of ROWS, (description fragment body)."
  (loop for (description fragment body) in rows
        do (is-body-refused description fragment body)))

(defun with-monitors (&rest monitors)
  (monitors-body-literal :monitors monitors))

(defun with-second-monitor (&rest overrides)
  (with-monitors (monitor-literal) (apply #'hosted-monitor-literal overrides)))

(defun with-monitor-context (&rest overrides)
  (monitors-body-literal :contexts (list (apply #'monitors-context-literal overrides))))

(defun with-cells (&rest cells)
  (with-monitor-context :cells cells))

(defun with-cell-a (&rest overrides)
  (with-cells (apply #'cell-literal overrides) (hosted-cell-literal)))

(defun with-cell-b (&rest overrides)
  (with-cells (cell-literal) (apply #'hosted-cell-literal overrides)))

(defun with-displaced (&rest overrides)
  (with-cell-b :displaced (apply #'displaced-literal overrides)))

(defun plist-without (plist key)
  (alexandria:remove-from-plist plist key))

(defun leaf-tree (&rest items)
  "A saved tree of the second monitor's cell holding ITEMS."
  (apply #'split-tree-literal "m2k7j4g" (mapcar #'saved-child-literal items)))

(defun overlay-body (role)
  "A body whose one context has ROLE and holds the window a1 in two cells, neither
monitor hosted."
  (monitors-body-literal
   :monitors (list (monitor-literal) (hosted-monitor-literal :held nil :host nil))
   :contexts (list (monitors-context-literal
                    :role role :name "term"
                    :cells (list (cell-literal)
                                 (hosted-cell-literal :tree (leaf-tree "a1")
                                                      :displaced nil))))))

(test the-valid-body-of-two-monitors-decodes
  (is-body-accepted "the body" (monitors-body-literal))
  (is-body-accepted "the body without the optional keys"
               (monitors-body-literal
                :contexts (list (plist-without
                                 (plist-without (plist-without (monitors-context-literal) :role)
                                                :style)
                                 :attributes))
                :windows (mapcar (lambda (window) (plist-without window :size))
                                 (three-windows))))
  (is-body-accepted "a window in two cells of a sequence context" (overlay-body :sequence))
  (is-body-accepted "a :gone leaf in a hosted cell" (with-cell-b :tree (leaf-tree :gone)))
  (is-body-accepted "an embed in a cell with no host"
               (with-cell-a :tree (split-tree-literal
                                   "p7w4n8d" (saved-child-literal '(:embed "k3m9q2x" "k7m2xpa")))
                            :guests (list (list '(:embed "k3m9q2x") "q4hd9tz")))))

(test each-monitor-check-is-made
  (are-bodies-refused
   (append
    (list (list "monitors not a list" "monitors are not a list"
                (monitors-body-literal :monitors 5))
          (list "no monitor" "holds no monitor" (monitors-body-literal :monitors nil))
          (list "a monitor not a list" "monitor is not a list" (with-monitors 5))
          (list "an odd plist" "key with no value" (with-monitors '(:id)))
          (list "an unknown key" "unknown key"
                (with-monitors (append (monitor-literal) '(:extra 1))))
          (list "a key twice" "twice" (with-monitors (append (monitor-literal) '(:host nil))))
          (list "a description that is no string" "description"
                (with-second-monitor :description 5))
          (list "a connector that is no string" "connector" (with-second-monitor :connector 5))
          (list "a held context that is no id" "held context" (with-second-monitor :held "Home"))
          (list "a host that is no id" "host is neither" (with-second-monitor :host 5))
          (list "a bad pad" "shown flag"
                (with-second-monitor :pad (pad-literal :shown 1))))
    (loop for key in '(:id :description :connector :held :host :pad)
          collect (list (format nil "no ~S" key) (format nil "has no ~S" key)
                        (with-monitors (plist-without (monitor-literal) key)))))))

(test each-id-check-of-a-body-that-names-monitors-is-made
  (are-bodies-refused
   (list (list "a monitor id not minted" "not a minted id" (with-second-monitor :id "not an id"))
         (list "two monitors of one id" "appears twice" (with-second-monitor :id "k7m2xpa"))
         (list "a monitor with a window's id" "appears twice" (with-second-monitor :id "q6n3w9e"))
         (list "a monitor with a container's id" "appears twice"
               (with-second-monitor :id "h5t2v6c"))
         (list "a monitor with a context's id" "appears twice"
               (with-second-monitor :id "k3m9q2x"))
         (list "a window id used twice" "appears twice"
               (monitors-body-literal
                :windows (list (window-literal :identifier "a1") (window-literal :identifier "a2")
                               (window-literal :identifier "a3" :id "r7d4f2s")))))))

(test each-host-check-is-made
  (are-bodies-refused
   (list (list "a host that is no monitor" "is no monitor" (with-second-monitor :host "b8r5y3z"))
         (list "hosts that go round" "go round"
               (with-monitors (monitor-literal :host "q4hd9tz") (hosted-monitor-literal)))
         (list "a monitor that hosts itself" "go round" (with-second-monitor :host "q4hd9tz")))))

(test each-check-of-a-context-s-cells-is-made
  (are-bodies-refused
   (append
    (list (list "a last monitor that is no id"
                "a context's last monitor is neither nil nor a minted id"
                (with-monitor-context :last-monitor 5))
          (list "cells not a list" "cells are not a list" (with-monitor-context :cells 5))
          (list "a cell missing" "has no cell" (with-cells (cell-literal)))
          (list "no cell for the first monitor" "has no cell" (with-cells (hosted-cell-literal)))
          (list "a cell twice" "two cells"
                (with-cells (cell-literal)
                  (cell-literal :tree (split-tree-literal "j4k5n6p") :guests nil)))
          (list "a cell for no monitor" "no monitor of the file"
                (with-cells (cell-literal) (hosted-cell-literal :monitor "b8r5y3z")))
          (list "contexts not a list" "contexts are not a list"
                (monitors-body-literal :contexts 5))
          (list "no context" "holds no context" (monitors-body-literal :contexts nil))
          (list "a context not a list" "context is not a list"
                (monitors-body-literal :contexts (list 5)))
          (list "a cell not a list" "cell is not a list" (with-cells 5))
          (list "a role that is no keyword" "role" (with-monitor-context :role "pad")))
    (loop for key in '(:id :ordinal :name :policy :visited :floats-shown :last-monitor :cells)
          collect (list (format nil "no ~S" key) (format nil "has no ~S" key)
                        (monitors-body-literal
                         :contexts (list (plist-without (monitors-context-literal) key)))))
    (loop for key in '(:monitor :tree :floating :guests :displaced)
          collect (list (format nil "a cell without ~S" key) (format nil "has no ~S" key)
                        (with-cells (cell-literal) (plist-without (hosted-cell-literal) key)))))))

(test each-check-of-what-a-cell-holds-is-made
  (are-bodies-refused
   (list (list "a tiled window in a hosted cell" "has a host" (with-cell-b :tree (leaf-tree "a1")))
         (list "a float in a hosted cell" "has a host"
               (with-cell-b :floating (list (floating-literal "a1"))))
         (list "an embed in a hosted cell" "has a host"
               (with-cell-b :tree (leaf-tree '(:embed "k3m9q2x"))))
         (list "a tree that is none" "tree is not a container" (with-cell-a :tree '(1 2 3)))
         (list "a float with no box" "no box"
               (with-cell-a :floating (list (floating-literal "a1" :box nil))))
         (list "a window twice in a cell" "a second time"
               (with-cell-a :floating (list (floating-literal "a1"))))
         (list "a window with no facts" "no facts"
               (with-cell-a :floating (list (floating-literal "zz"))))
         (list "a window in two cells of the pins" "a second time" (overlay-body :pinned))
         (list "a window in two cells of a pad" "a second time" (overlay-body :pad)))))

(test each-guest-check-is-made
  (are-bodies-refused
   (loop for (description fragment guests)
           in '(("guests not a list" "guests are not a list" 5)
                ("a guest not a list" "guest is not a list" (5))
                ("a dotted guest" "guest is not a list" (("a1" . "q4hd9tz")))
                ("a guest owed to none" "owed to no monitor" (("a1")))
                ("a guest owed to no id" "owed to no monitor" (("a1" "Home")))
                ("a bad guest after a sound one" "guest is not a list" (("a1" "q4hd9tz") 5))
                ("a bad id after a sound one" "owed to no monitor" (("a1" "q4hd9tz" "Home")))
                ("an embed on the monitor nil" "monitor id NIL"
                 (((:embed "k3m9q2x" nil) "q4hd9tz")))
                ("a number for an item" "item is neither" ((5 "q4hd9tz")))
                ("a container for an item" "item is neither" (((:container) "q4hd9tz")))
                ("an embed of nothing for an item" "embed is not" (((:embed) "q4hd9tz"))))
         collect (list description fragment (with-cell-a :guests guests)))))

(defun second-context-displacing (id)
  "The valid body with a second context, the second monitor's cell of which has displaced a
container of ID."
  (flet ((empty (id)
           (split-tree-literal id)))
    (monitors-body-literal
     :contexts
     (list (monitors-context-literal)
           (monitors-context-literal
            :id "b8r5y3z" :ordinal 2 :last-monitor nil
            :cells (list (cell-literal :tree (empty "j4k5n6p") :guests nil)
                         (hosted-cell-literal
                          :tree (empty "j4k5n6q")
                          :displaced (displaced-literal :tree (empty id)))))))))

(test a-nil-key-is-an-unknown-one
  (flet ((odd (plist)
           (append plist '(nil 1))))
    (are-bodies-refused
     (loop for (description body)
             in (list (list "on a monitor" (with-monitors (odd (monitor-literal))))
                      (list "on a cell" (with-cells (odd (cell-literal)) (hosted-cell-literal)))
                      (list "on a context"
                            (monitors-body-literal
                             :contexts (list (odd (monitors-context-literal)))))
                      (list "on a window"
                            (monitors-body-literal
                             :windows (cons (odd (first (three-windows))) (rest (three-windows)))))
                      (list "on a pad" (with-second-monitor :pad (odd (pad-literal))))
                      (list "on a displacement" (with-cell-b :displaced (odd (displaced-literal))))
                      (list "on the body" (odd (monitors-body-literal))))
           collect (list description "unknown key NIL" body)))
    (is-body-refused "on an old body" "unknown key NIL" (odd (body-literal)) 14)
    (is-problem "on an old body, read live" (odd (body-literal)))))

(test each-displacement-check-is-made
  (are-bodies-refused
   (list (list "not a list" "displacement is not a list" (with-cell-b :displaced 5))
         (list "no floating list" "has no :FLOATING"
               (with-cell-b :displaced (plist-without (displaced-literal) :floating)))
         (list "an unknown key" "unknown key"
               (with-cell-b :displaced (append (displaced-literal) '(:extra 1))))
         (list "no tree" "tree is not a list" (with-displaced :tree 5))
         (list "a float that is none" "floating entry is not a list"
               (with-displaced :floating '(5)))
         (list "a window twice" "a second time"
               (with-displaced :floating (list (floating-literal "a1"))))
         (list "a window with no facts" "no facts" (with-displaced :tree (leaf-tree "zz")))
         (list "a container id twice" "appears twice"
               (with-displaced :tree (leaf-tree (split-tree-literal "m2k7j4g"))))
         (list "a container id not minted" "not a minted id"
               (with-displaced :tree (split-tree-literal "no way")))
         (list "a context's id" "appears twice"
               (with-displaced :tree (split-tree-literal "k3m9q2x")))
         (list "a window's id" "appears twice"
               (with-displaced :tree (split-tree-literal "q6n3w9e")))
         (list "a monitor's id" "appears twice"
               (with-displaced :tree (split-tree-literal "k7m2xpa")))
         (list "the id of a float's container" "appears twice"
               (with-displaced
                :floating (list (floating-literal (split-tree-literal "k3m9q2x")))))
         (list "two displacements of one context with one container id" "appears twice"
               (with-cells (cell-literal :displaced (displaced-literal :tree (leaf-tree)))
                           (hosted-cell-literal)))
         (list "two displacements of two contexts with one container id" "appears twice"
               (second-context-displacing "m2k7j4g"))
         (list "a context's id, in the second context" "appears twice, here on a displaced"
               (second-context-displacing "k3m9q2x")))))

(test each-check-of-the-focus-and-the-body-is-made
  (are-bodies-refused
   (append
    (list (list "focus not a list" "focus is not a list" (monitors-body-literal :focus 5))
          (list "a pair" "focus entry" (monitors-body-literal :focus '(("k3m9q2x" . "a1"))))
          (list "two parts" "focus entry" (monitors-body-literal :focus '(("k3m9q2x" "a1"))))
          (list "a part that is no string" "focus entry"
                (monitors-body-literal :focus '(("k3m9q2x" 5 "a1"))))
          (list "a body that is no list" "body is not a list" 5)
          (list "an unknown key" "unknown key" (append (monitors-body-literal) '(:pad nil)))
          (list "a key twice" "twice" (append (monitors-body-literal) '(:focus nil)))
          (list "an old body" "unknown key :PAD" (body-literal)))
    (loop for key in '(:monitors :contexts :windows :focus)
          collect (list (format nil "no ~S" key) (format nil "has no ~S" key)
                        (plist-without (monitors-body-literal) key)))))
  (is-body-refused "a new body under 14" "unknown key :MONITORS" (monitors-body-literal) 14))

(defun perturbations (form junk)
  "Every copy of FORM with one of its parts, or the whole, replaced by one of JUNK, or with
a NIL key after one of its lists."
  (append junk
          (when (and (consp form) (alexandria:proper-list-p form))
            (list (append form '(nil 1))))
          (when (consp form)
            (append (mapcar (lambda (head) (cons head (cdr form)))
                            (perturbations (car form) junk))
                    (mapcar (lambda (tail) (cons (car form) tail))
                            (perturbations (cdr form) junk))))))

(test no-body-makes-the-decoder-signal
  (let ((junk '(nil 5 "x" :a (a . b) (:a) (:embed) (:embed . 5) (:container) ((5))))
        (bad '()))
    (loop for (body format) in (list (list (monitors-body-literal) +monitors-format+)
                                     (list (body-literal :pad (pad-literal)) 14))
          do (dolist (odd (perturbations body junk))
               (handler-case
                   (multiple-value-bind (saved problem) (decode-monitors-body odd format)
                     (unless (if saved (null problem) (stringp problem))
                       (push (list :no-answer odd) bad)))
                 (serious-condition (condition) (push (list (type-of condition) odd) bad)))))
    (is (null bad) "~D bodies: ~S" (length bad) (subseq bad 0 (min 3 (length bad))))))

;;; upgraded-body

(test upgraded-body-gives-an-old-body-one-monitor-with-the-pad-and-the-focus
  (let* ((body (body-literal :pad (pad-literal)))
         (before (copy-tree body)))
    (multiple-value-bind (new problem) (upgraded-body body)
      (is (null problem) "~A" problem)
      (is (equal (list (list :id "m" :description nil :connector nil :held nil :host nil
                             :pad (pad-literal)))
                 (getf new :monitors)))
      (is (equal (list (append (plist-without (plist-without (context-literal) :tree) :floating)
                               (list :last-monitor "m"
                                     :cells (list (list :monitor "m"
                                                        :tree (getf (context-literal) :tree)
                                                        :floating nil :guests nil
                                                        :displaced nil)))))
                 (getf new :contexts)))
      (is (equal '(("k3m9q2x" "m" "a1b2c3d4e5f6")) (getf new :focus)))
      (is (equal (getf body :windows) (getf new :windows)))
      (is (equal before body) "the argument was changed"))))

(test upgraded-body-keeps-a-context-s-floats
  (let* ((floats (list (floating-literal "a1b2c3d4e5f6")))
         (new (upgraded-body (body-literal :contexts (list (context-literal :floating floats))))))
    (is (equal floats (getf (first (getf (first (getf new :contexts)) :cells)) :floating)))))

(test the-checked-in-old-files-read-through-upgraded-body
  (dolist (name '("format-14" "format-8"))
    (multiple-value-bind (body format) (read-fixture-body name)
      (multiple-value-bind (saved problem) (decode-monitors-body body format)
        (is (null problem) "~A: ~A" name problem)
        (when saved
          (is (equal '("m") (mapcar #'monitor-facts-id (saved-state-monitors saved))) "~A" name)
          (is (equal "k3m9q2x" (getf (only-pad saved) :id)) "~A" name)
          (is (equal '(("k3m9q2x" "m" "p") ("ctxa" "m" "a")) (saved-state-focus saved)) "~A" name)
          (dolist (context (saved-state-contexts saved))
            (is (equal "m" (context-facts-last-monitor context)) "~A" name)
            (is (equal "m" (cell-facts-monitor (only-cell context))) "~A" name)
            (is (null (cell-facts-guests (only-cell context))) "~A" name)))))))

(test an-old-body-is-checked-by-the-old-rules-before-it-is-rewritten
  (flet ((context-body (context) (body-literal :contexts (list context))))
    (loop for (description fragment body)
            in (list (list "a missing body key" "has no :PAD" (plist-without (body-literal) :pad))
                     (list "a body key twice" "twice" (append (body-literal) '(:windows nil)))
                     (list "a missing context key" "has no :TREE"
                           (context-body (plist-without (context-literal) :tree)))
                     (list "a context key twice" "twice"
                           (context-body (append (context-literal) '(:floating nil))))
                     (list "a new context key" "unknown key :CELLS"
                           (context-body (append (context-literal) '(:cells nil))))
                     (list "contexts not a list" "contexts are not a list"
                           (body-literal :contexts 5))
                     (list "a context not a list" "context is not a list" (context-body 5))
                     (list "a focus entry not a pair" "focus entry"
                           (body-literal :focus '(("k3m9q2x" "a1b2c3d4e5f6"))))
                     (list "an id that is the constant" "appears twice"
                           (body-literal :windows (list (window-literal :id "m")))))
          do (is-body-refused description fragment body 14))
    (is-body-refused "an old body under 15" "unknown key :PAD" (body-literal))))

(test an-embed-with-no-monitor-id-is-of-the-constant-monitor
  (is (equal "m" (saved-embed-monitor '(:embed "ctxb"))))
  (is (equal "q4hd9tz" (saved-embed-monitor '(:embed "ctxb" "q4hd9tz")))))

(test the-live-reader-takes-an-embed-with-or-without-its-monitor
  (flet ((body (embed)
           (in-context :tree (saved-tree-literal :children (list (saved-child-literal embed))))))
    (is (decode-body (body '(:embed "b8r5y3z"))))
    (is (decode-body (body '(:embed "b8r5y3z" "q4hd9tz"))))
    (is-problem "a monitor that is no id" (body '(:embed "b8r5y3z" "Home")))
    (is-problem "a monitor that is nil" (body '(:embed "b8r5y3z" nil)))
    (is-problem "four parts" (body '(:embed "b8r5y3z" "q4hd9tz" 1)))))

;;; References that lead nowhere

(defun decoded-state (body)
  (multiple-value-bind (saved problem) (decode-monitors-body body +monitors-format+)
    (is (null problem) "~A" problem)
    saved))

(defun settled-body (body)
  "What SETTLED-REFERENCES answers for BODY decoded: (values saved-state notes)."
  (settled-references (decoded-state body)))

(defun first-monitor-facts (state)
  (first (saved-state-monitors state)))

(defun first-cell-of (state)
  (first (saved-context-cells (first (saved-state-contexts state)))))

(defun context-role-literal (id role &key (ordinal 2) name)
  "Another context, of no window, of ID and ROLE."
  (flet ((empty (end)
           (split-tree-literal (format nil "~A~A" (subseq id 0 6) end))))
    (monitors-context-literal
     :id id :role role :ordinal ordinal :name name :last-monitor nil
     :cells (list (cell-literal :tree (empty "p") :guests nil)
                  (hosted-cell-literal :tree (empty "q") :displaced nil)))))

(defun body-holding (held &rest contexts)
  "A body whose first monitor holds HELD, with the default context and CONTEXTS."
  (monitors-body-literal
   :monitors (list (monitor-literal :held held) (hosted-monitor-literal))
   :contexts (cons (monitors-context-literal) contexts)))

(test a-hold-of-no-context-of-the-sequence-is-dropped
  (flet ((held (body) (monitor-facts-held (first-monitor-facts (settled-body body)))))
    (is (equal "k3m9q2x" (held (body-holding "k3m9q2x"))))
    (is (null (held (body-holding "b8r5y3z"))) "a context not in the file")
    (is (null (held (body-holding "b8r5y3z" (context-role-literal "b8r5y3z" :pad :name "term"))))
        "a pad")))

(test a-pinned-context-is-no-hold-and-a-demoted-one-is
  (flet ((held (body) (monitor-facts-held (first-monitor-facts (settled-body body)))))
    (is (null (held (body-holding "b8r5y3z" (context-role-literal "b8r5y3z" :pinned)))))
    (is (equal "c8r5y3z"
               (held (body-holding "c8r5y3z" (context-role-literal "b8r5y3z" :pinned)
                              (context-role-literal "c8r5y3z" :pinned :ordinal 3)))))))

(test a-pad-that-is-not-restored-is-dropped-with-its-note
  (flet ((body (pad)
           (monitors-body-literal
            :monitors (list (monitor-literal :pad pad) (hosted-monitor-literal))
            :contexts (list (monitors-context-literal)
                            (context-role-literal "b8r5y3z" :pad :name "term")))))
    (multiple-value-bind (state notes) (settled-body (body (pad-literal :id "b8r5y3z")))
      (is (equal (pad-literal :id "b8r5y3z") (monitor-facts-pad (first-monitor-facts state))))
      (is (null notes)))
    (multiple-value-bind (state notes) (settled-body (body (pad-literal :id "k3m9q2x")))
      (is (null (monitor-facts-pad (first-monitor-facts state))))
      (is (= 1 (length notes)))
      (is (search "k3m9q2x" (first notes))))))

(test a-last-monitor-of-no-monitor-is-dropped
  (flet ((last-of (id)
           (context-facts-last-monitor
            (first (saved-state-contexts
                    (settled-body (with-monitor-context :last-monitor id)))))))
    (is (equal "q4hd9tz" (last-of "q4hd9tz")))
    (is (null (last-of "b8r5y3z")))))

(test an-embed-that-leads-nowhere-is-gone
  (labels ((nested (embed)
             (split-tree-literal "p7w4n8d"
                                 (saved-child-literal
                                  (split-tree-literal "h5t2v6c" (saved-child-literal embed)))))
           (body (embed)
           (monitors-body-literal
            :contexts (list (monitors-context-literal
                             :cells (list (cell-literal
                                           :tree (nested embed))
                                          (hosted-cell-literal
                                           :displaced (displaced-literal
                                                       :tree (leaf-tree embed)))))
                            (context-role-literal "b8r5y3z" :sequence))))
           (first-item (tree)
             (fourth (first (fifth tree))))
           (embeds (state)
             (destructuring-bind (first second)
                 (saved-context-cells (first (saved-state-contexts state)))
               (list (first-item (first-item (cell-facts-tree first)))
                     (first-item (getf (cell-facts-displacement second) :tree))))))
    (loop for (description embed kept-p)
            in '(("a home in the file" (:embed "b8r5y3z" "q4hd9tz") t)
                 ("no such context" (:embed "c8r5y3z" "q4hd9tz") nil)
                 ("its own context" (:embed "k3m9q2x" "q4hd9tz") nil)
                 ("no such monitor" (:embed "b8r5y3z" "c8r5y3z") nil)
                 ("no monitor id, and no monitor m" (:embed "b8r5y3z") nil))
          do (let ((expected (if kept-p embed :gone)))
               (is (equal (list expected expected) (embeds (settled-body (body embed))))
                   "~A" description)))))

(test a-guest-that-leads-nowhere-is-dropped
  (flet ((guests (guests &optional (tree (split-tree-literal
                                          "p7w4n8d" (saved-child-literal "a1")
                                          (saved-child-literal '(:embed "b8r5y3z" "q4hd9tz")))))
           (cell-facts-guests
            (first-cell-of
             (settled-body
              (monitors-body-literal
               :contexts (list (monitors-context-literal
                                :cells (list (cell-literal :tree tree :guests guests)
                                             (hosted-cell-literal :displaced nil)))
                               (context-role-literal "b8r5y3z" :sequence))))))))
    (is (equal '(("a1" "q4hd9tz")) (guests '(("a1" "b8r5y3z" "q4hd9tz"))))
        "an unknown monitor goes")
    (is (equal '(("a1" "q4hd9tz" "k7m2xpa")) (guests '(("a1" "q4hd9tz" "k7m2xpa"))))
        "the cell's own stays beside another")
    (is (null (guests '(("a1" "k7m2xpa" "b8r5y3z")))) "only the cell's own is left")
    (is (null (guests '(("a1" "b8r5y3z")))) "none is left")
    (is (null (guests '(("a2" "q4hd9tz")))) "the cell does not hold it")
    (is (equal '(("a2" "q4hd9tz"))
               (cell-facts-guests
                (first-cell-of
                 (settled-body
                  (with-cell-a :tree (split-tree-literal "p7w4n8d")
                               :floating (list (floating-literal "a2"))
                               :guests '(("a2" "q4hd9tz")))))))
        "a float is held")
    (is (equal '(((:embed "b8r5y3z" "q4hd9tz") "q4hd9tz"))
               (guests '(((:embed "b8r5y3z" "q4hd9tz") "q4hd9tz"))))
        "an embed by both ids")
    (is (null (guests '(((:embed "b8r5y3z" "k7m2xpa") "q4hd9tz")))) "another monitor's cell")
    (is (null (guests '(((:embed "c8r5y3z" "q4hd9tz") "q4hd9tz")))) "another context")))

(test an-embed-guest-with-no-monitor-id-is-of-the-constant-monitor
  (let* ((state (decoded-state
                 (monitors-body-literal
                  :monitors (list (monitor-literal) (hosted-monitor-literal :id "m"))
                  :contexts (list (monitors-context-literal
                                   :last-monitor nil
                                   :cells (list (cell-literal
                                                 :tree (split-tree-literal
                                                        "p7w4n8d"
                                                        (saved-child-literal '(:embed "b8r5y3z")))
                                                 :guests '(((:embed "b8r5y3z" "m") "m")))
                                                (hosted-cell-literal :monitor "m")))
                                  (monitors-context-literal
                                   :id "b8r5y3z" :ordinal 2 :last-monitor nil
                                   :cells (list (cell-literal :tree (split-tree-literal "j4k5n6p")
                                                              :guests nil)
                                                (hosted-cell-literal
                                                 :monitor "m" :tree (split-tree-literal "j4k5n6q")
                                                 :displaced nil))))
                  :focus nil))))
    (is (equal '(((:embed "b8r5y3z" "m") "m"))
               (cell-facts-guests (first-cell-of (settled-references state)))))))

(defun dressed-tree-literal (id embed)
  "A saved tree of ID whose one child, weighted, marked and with a width, is a container
with params that holds EMBED and a window."
  (saved-tree-literal
   :id id :rule '("ORRERY.MODEL" "SHARE-H") :params '(:share-h (:gap 2))
   :children (list (saved-child-literal
                    (saved-tree-literal
                     :id (format nil "~Az" (subseq id 0 6))
                     :rule '("ORRERY.MODEL" "MASTER-STACK")
                     :params '(:master-stack (:ratio 3/5))
                     :children (list (saved-child-literal embed :weight 3 :width 1/4)
                                     (saved-child-literal "a1")))
                    :weight 2 :marks '(:minimised :on) :width 1/2))))

(test settling-changes-only-the-embed-that-is-lost
  (let* ((lost '(:embed "c8r5y3z" "q4hd9tz"))
         (floats (list (floating-literal "a2")))
         (cells (saved-context-cells
                 (first (saved-state-contexts
                         (settled-body
                          (with-cells
                            (cell-literal :tree (dressed-tree-literal "p7w4n8d" lost) :guests nil)
                            (hosted-cell-literal
                             :displaced (displaced-literal
                                         :tree (dressed-tree-literal "m2k7j4g" lost)
                                         :floating floats)))))))))
    (is (equal (dressed-tree-literal "p7w4n8d" :gone) (cell-facts-tree (first cells))))
    (is (equal (list :tree (dressed-tree-literal "m2k7j4g" :gone) :floating floats)
               (cell-facts-displacement (second cells))))))

(test a-guest-of-a-lost-embed-goes-with-it
  (let* ((lost '(:embed "c8r5y3z" "q4hd9tz"))
         (cell (first-cell-of
                (settled-body
                 (with-cell-a :tree (split-tree-literal "p7w4n8d" (saved-child-literal lost))
                              :guests (list (list lost "q4hd9tz")))))))
    (is (equal (split-tree-literal "p7w4n8d" (saved-child-literal :gone)) (cell-facts-tree cell)))
    (is (null (cell-facts-guests cell)))))

(test a-focus-entry-that-leads-nowhere-is-dropped
  (is (equal '(("k3m9q2x" "k7m2xpa" "a1"))
             (saved-state-focus
              (settled-body (monitors-body-literal
                        :focus '(("b8r5y3z" "k7m2xpa" "a1")
                                 ("k3m9q2x" "k7m2xpa" "a1")
                                 ("k3m9q2x" "b8r5y3z" "a1"))))))))

(test settling-references-keeps-what-leads-somewhere
  (let* ((state (decoded-state (monitors-body-literal)))
         (kept (settled-references state)))
    (is (every #'orrery.model::monitor-facts-equal-p
               (saved-state-monitors state) (saved-state-monitors kept)))
    (is (equal (window-facts-forms (saved-state-windows state))
               (window-facts-forms (saved-state-windows kept))))))

(test settling-references-leaves-the-state-it-was-given
  (let* ((state (decoded-state
                 (monitors-body-literal
                  :monitors (list (monitor-literal :held "b8r5y3z") (hosted-monitor-literal))
                  :contexts (list (monitors-context-literal
                                   :last-monitor "b8r5y3z"
                                   :cells (list (cell-literal
                                                 :tree (split-tree-literal
                                                        "p7w4n8d"
                                                        (saved-child-literal '(:embed "c8r5y3z")))
                                                 :guests '(("a1" "b8r5y3z")))
                                                (hosted-cell-literal)))))))
         (context (first (saved-state-contexts state)))
         (cell (first (saved-context-cells context)))
         (tree (copy-tree (cell-facts-tree cell))))
    (settled-references state)
    (is (equal "b8r5y3z" (monitor-facts-held (first-monitor-facts state))))
    (is (equal "b8r5y3z" (context-facts-last-monitor context)))
    (is (equal tree (cell-facts-tree cell)))
    (is (equal '(("a1" "b8r5y3z")) (cell-facts-guests cell)))))

;;; The ids of a state that names its monitors

(test the-ids-of-a-state-take-in-its-monitors-and-its-displacements
  (let ((ids (saved-state-ids
              (decoded-state
               (with-displaced
                :tree (leaf-tree (split-tree-literal "d4k8n6p"))
                :floating (list (floating-literal (split-tree-literal "c4k8n6p"))))))))
    (is (subsetp '("k7m2xpa" "q4hd9tz" "d4k8n6p" "c4k8n6p") ids :test #'string=) "~S" ids)
    (is (not (member nil ids))))
  (is (not (member nil (saved-state-ids
                        (decode-restart-text (restart-file-fixture "format-14")))))))
