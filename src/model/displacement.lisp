(in-package #:orrery.model)

;;;; What a cell holds moves to another display's cell when its own display goes, and
;;;; comes back when it returns. A leaf, a window or an embed, is owed to a monitor when
;;;; it goes back to it. See SL-058's design § Displacing a cell and § Taking windows
;;;; back. A monitor is named here by its id alone.

(defstruct (guest (:copier nil) (:constructor guest (leaf owed-to)))
  "What the cell that holds LEAF owes: OWED-TO, the ids of the monitors LEAF belongs to,
the cell's own among them when it stays there too. A leaf with no guest belongs to its
cell alone."
  (leaf nil :read-only t)
  (owed-to '() :type list :read-only t))

(defstruct (displacement (:copier nil) (:constructor displacement (tree floating)))
  "The TREE and FLOATING list an emptied cell had when its display went, kept for its
return: the places of what comes back, and the marks of what does not leave the host
\(TAKE-BACK). A record, not a membership: the cell holds none of their windows."
  (tree nil :type container :read-only t)
  (floating '() :type list :read-only t))

(defstruct (contents (:copier nil) (:constructor contents (tree floating &optional guests)))
  "What a cell holds: its TREE, its FLOATING list and its GUESTS."
  (tree nil :type container :read-only t)
  (floating '() :type list :read-only t)
  (guests '() :type list :read-only t))

(defun contents-leaves (contents)
  "The windows and embeds of CONTENTS: the tree's in tree order, then the floats'."
  (append (tree-leaves (contents-tree contents))
          (loop for entry in (contents-floating contents)
                append (item-leaves (child-item entry)))))

(defun contents-open-leaves (contents)
  "Those of CONTENTS-LEAVES that no minimised mark puts out of view, their own or that of a
container above them."
  (append (open-leaves (contents-tree contents))
          (loop for entry in (contents-floating contents)
                unless (marked-minimised-p entry)
                  append (open-leaves (child-item entry)))))

(defun leaves-in (leaves others)
  "Those of LEAVES that are also among OTHERS (SAME-LEAF-P)."
  (also-in leaves others :test #'same-leaf-p))

(defun owed-to (contents leaf id)
  "The ids of the monitors LEAF is owed to, by CONTENTS of a cell of the monitor of ID:
what its guest says, or ID alone; none when CONTENTS does not hold it."
  (when (member leaf (contents-leaves contents) :test #'same-leaf-p)
    (let ((guest (find leaf (contents-guests contents)
                       :key #'guest-leaf :test #'same-leaf-p)))
      (if guest (guest-owed-to guest) (list id)))))

(defun guests-among (leaves id ids-of)
  "The guests of a cell of the monitor of ID that holds LEAVES, each owed to the ids
IDS-OF answers for it: none for a leaf owed to no other monitor."
  (loop for leaf in leaves
        for ids = (funcall ids-of leaf)
        when (remove id ids :test #'equal)
          collect (guest leaf ids)))

(defun displacement-without-ids (displacement taken-p)
  "DISPLACEMENT without the container ids TAKEN-P accepts."
  (flet ((without (child) (without-ids child taken-p)))
    (displacement (child-item (without (child (displacement-tree displacement))))
                  (mapcar #'without (displacement-floating displacement)))))

(defun owed-only-to (contents ids)
  "CONTENTS with each leaf that is owed to some of the monitors of IDS owed to those alone."
  (contents (contents-tree contents) (contents-floating contents)
            (loop for guest in (contents-guests contents)
                  for owed = (also-in (guest-owed-to guest) ids)
                  collect (if owed (guest (guest-leaf guest) owed) guest))))

(defun settled-guests (contents id owed-p)
  "The guests of CONTENTS, those of a cell of the monitor of ID, less the leaves it does not
hold and the monitors, other than its own, whose id OWED-P does not accept: the same list
when none of them goes."
  (flet ((form (guest) (cons (guest-leaf guest) (guest-owed-to guest))))
    (let ((guests (contents-guests contents))
          (settled (guests-among (contents-leaves contents) id
                                 (lambda (leaf)
                                   (remove-if-not (lambda (owed)
                                                    (or (equal owed id) (funcall owed-p owed)))
                                                  (owed-to contents leaf id))))))
      (if (equal (mapcar #'form guests) (mapcar #'form settled))
          guests
          settled))))

;;; A blank host shows what enters it as it was: its root takes the rule and params of the
;;; root that enters, and keeps its own in params under :OWN-ROOT until it is blank again.
;;; They are params so that the restart file has them. That holds a rule as a param's value
;;; and no deeper, so each rule's params are an entry of their own: first (:rule RULE),
;;; then (:params-of RULE-KEY . ENTRY) for each of the root's entries.

(defun own-root-entries (tree)
  "What the root TREE keeps of its own rule and params, as above; NIL when it shows them."
  (loop for (key entry) on (container-params tree) by #'cddr
        when (eq key :own-root)
          collect entry))

(defun without-own-root (tree)
  "TREE with the rule and params it shows for its own; TREE itself when they are."
  (if (own-root-entries tree)
      (rebuild-container tree :params (alexandria:remove-from-plist (container-params tree)
                                                                    :own-root))
      tree))

(defun with-own-root (tree)
  "TREE with its own rule and params again; TREE itself when it shows them. A rule that a
restart did not find leaves it the one it shows."
  (destructuring-bind (&optional rule &rest params) (own-root-entries tree)
    (if (or rule params)
        (rebuild-container tree
                           :rule (getf rule :rule (container-rule tree))
                           :params (loop for (nil key . entry) in params
                                         append (list key entry)))
        tree)))

(defun settled-root (tree guests)
  "TREE, the tree of a cell with GUESTS, with the root it is to have: its own again once it
is blank, and the one it shows for its own once the cell has no guest. TREE itself when
that changes nothing."
  (cond ((null (container-children tree)) (with-own-root tree))
        (guests tree)
        (t (without-own-root tree))))

(defun tree-as-entered (tree going)
  "TREE, which is blank, once what GOING has entered it whole: the root of GOING but for its
id, keeping TREE's own rule and params (OWN-ROOT-ENTRIES)."
  (let ((own (with-own-root tree))
        (entering (child-item (without-ids (child (without-own-root going))))))
    (rebuild-container
     entering
     :id (container-id tree)
     :params (append (container-params entering)
                     (list :own-root (list :rule (container-rule own)))
                     (loop for (key entry) on (container-params own) by #'cddr
                           append (list :own-root (list* :params-of key entry)))))))

(defun tree-with-group (tree going)
  "TREE with the children of GOING, another tree, last in its root in one container, as
they were arranged there (RUN-CONTAINER), without ids."
  (tree-insert tree
               (child-item (without-ids
                            (child (run-container (without-own-root going)
                                                  (mapcar #'child-item
                                                          (container-children going))))))
               :last))

(defun tree-with-entering (tree going)
  "TREE, a host's, with what GOING, another tree, has: whole when TREE is blank
\(TREE-AS-ENTERED), else as one group (TREE-WITH-GROUP). TREE itself when GOING is blank."
  (cond ((null (container-children going)) tree)
        ((null (container-children tree)) (tree-as-entered tree going))
        (t (tree-with-group tree going))))

(defun displace (going id host host-id)
  "What the cell of the monitor of HOST-ID, which has HOST, has once it holds what GOING,
the contents of the same context's cell for the monitor of ID, holds: GOING's tiles
\(TREE-WITH-ENTERING) and its floats last, with their boxes. A leaf HOST has already
stays as it is there. Each leaf is owed to the monitors either cell owes it to. The
containers that enter have no ids, and a float may be left for SETTLED-ENTRY to settle."
  (let* ((held (contents-leaves host))
         (leaves (contents-leaves going)))
    (multiple-value-bind (tree floating)
        (without-windows (contents-tree going) (contents-floating going)
                         (leaves-in leaves held))
      (contents (tree-with-entering (contents-tree host) tree)
                (append (contents-floating host) (mapcar #'without-ids floating))
                (guests-among (append held (only-in leaves held :test #'same-leaf-p))
                              host-id
                              (lambda (leaf)
                                (append (owed-to host leaf host-id)
                                        (owed-to going leaf id))))))))

(defun marked-as-in (contents host leaves)
  "The tree and the floating list of CONTENTS, as two values, where each of LEAVES, in both
CONTENTS and HOST, has the marks it has in HOST: its zooms, and whether it is minimised. In
view in HOST, it is in view here: each container above it is opened. Out of view in HOST, it
is so here, by a container that stays minimised, where its own mark is kept, or by a mark of
its own: in HOST a container may have given its mark to the one window left in it."
  (let ((tree (contents-tree contents))
        (floating (contents-floating contents))
        (held (contents-leaves host))
        (open (contents-open-leaves host)))
    (flet ((mark (leaf function)
             (setf (values tree floating)
                   (with-occurrence-marks tree floating leaf function))))
      (dolist (leaf leaves)
        (let ((there (occurrence-marks (contents-tree host) (contents-floating host)
                                       (find leaf held :test #'same-leaf-p))))
          (mark leaf (lambda (marks)
                       (with-mark there :minimised (getf marks :minimised))))))
      (dolist (leaf (leaves-in leaves open))
        (setf (values tree floating) (unsuppressing tree floating leaf)))
      (dolist (leaf (only-in (leaves-in leaves (contents-open-leaves (contents tree floating)))
                             open :test #'same-leaf-p))
        (mark leaf (lambda (marks) (with-mark marks :minimised :on)))))
    (values tree floating)))

(defun take-back (displacement id standing host host-id)
  "What the emptied cell of the monitor of ID has when that returns, and what the cell of
the monitor of HOST-ID, which has HOST, has then: two CONTENTS. STANDING are the ids of
the monitors whose windows went where ID's did, ID among them. Each leaf HOST owes to one
of those returns, wherever HOST has it, to its place in DISPLACEMENT, whose ids are kept,
and takes with it what it is owed to there. One that leaves HOST so has the marks it has
there, the newer (MARKED-AS-IN). It stays in HOST too while it is owed to another monitor,
and then the one that returns has the marks of DISPLACEMENT: they are two occurrences. One
that DISPLACEMENT lacks has no place, so it only stays. Each tree has its root settled
\(SETTLED-ROOT). A float may be left for
SETTLED-ENTRY to settle."
  (let* ((had (contents (displacement-tree displacement)
                        (displacement-floating displacement)))
         (saved (contents-leaves had))
         (held (contents-leaves host)))
    (labels ((going (leaf)
               (when (member leaf saved :test #'same-leaf-p)
                 (also-in (owed-to host leaf host-id) standing)))
             (left (leaf)
               (only-in (owed-to host leaf host-id) (going leaf)))
             (contents-owed (tree floating leaves id ids-of)
               (let ((guests (guests-among (remove-if-not ids-of leaves) id ids-of)))
                 (multiple-value-bind (tree floating)
                     (without-windows tree floating (remove-if ids-of leaves))
                   (contents (settled-root tree guests) floating guests)))))
      (multiple-value-bind (tree floating)
          (marked-as-in had host (remove-if #'left (remove-if-not #'going saved)))
        (values (contents-owed tree floating saved id #'going)
                (contents-owed (contents-tree host) (contents-floating host) held
                               host-id #'left))))))
