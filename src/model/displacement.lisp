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
return. A record, not a membership: the cell holds none of their windows."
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

(defun tree-with-group (tree going)
  "TREE with the children of GOING, another tree, last in its root in one container, as
they were arranged there (RUN-CONTAINER), without ids; TREE itself when there are none."
  (let ((items (mapcar #'child-item (container-children going))))
    (if items
        (tree-insert tree
                     (child-item (without-ids (child (run-container going items))))
                     :last)
        tree)))

(defun displace (going id host host-id)
  "What the cell of the monitor of HOST-ID, which has HOST, has once it holds what GOING,
the contents of the same context's cell for the monitor of ID, holds: GOING's tiles as one
group (TREE-WITH-GROUP) and its floats last, with their boxes. A leaf HOST has already
stays as it is there. Each leaf is owed to the monitors either cell owes it to. The
containers that enter have no ids, and a float may be left for SETTLED-ENTRY to settle."
  (let* ((held (contents-leaves host))
         (leaves (contents-leaves going)))
    (multiple-value-bind (tree floating)
        (without-windows (contents-tree going) (contents-floating going)
                         (leaves-in leaves held))
      (contents (tree-with-group (contents-tree host) tree)
                (append (contents-floating host) (mapcar #'without-ids floating))
                (guests-among (append held (only-in leaves held :test #'same-leaf-p))
                              host-id
                              (lambda (leaf)
                                (append (owed-to host leaf host-id)
                                        (owed-to going leaf id))))))))

(defun take-back (displacement id standing host host-id)
  "What the emptied cell of the monitor of ID has when that returns, and what the cell of
the monitor of HOST-ID, which has HOST, has then: two CONTENTS. STANDING are the ids of
the monitors whose windows went where ID's did, ID among them. Each leaf HOST owes to one
of those returns, wherever HOST has it, to its place in DISPLACEMENT, whose ids and marks
are kept, and takes with it what it is owed to there. It stays in HOST too while it is
owed to another monitor; and one that DISPLACEMENT lacks has no place, so it only stays.
A float may be left for SETTLED-ENTRY to settle."
  (let* ((tree (displacement-tree displacement))
         (floating (displacement-floating displacement))
         (saved (contents-leaves (contents tree floating)))
         (held (contents-leaves host)))
    (labels ((going (leaf)
               (when (member leaf saved :test #'same-leaf-p)
                 (also-in (owed-to host leaf host-id) standing)))
             (left (leaf)
               (only-in (owed-to host leaf host-id) (going leaf)))
             (contents-owed (tree floating leaves id ids-of)
               (multiple-value-call #'contents
                 (without-windows tree floating (remove-if ids-of leaves))
                 (guests-among (remove-if-not ids-of leaves) id ids-of))))
      (values (contents-owed tree floating saved id #'going)
              (contents-owed (contents-tree host) (contents-floating host) held
                             host-id #'left)))))
