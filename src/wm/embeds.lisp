(in-package #:orrery.wm)

;;; Embeds: a leaf of one context's tree that shows another context's tiles. The
;;; host's cell stores the leaf and the home keeps the windows, so an item a cell
;;; shows may be stored in another. What follows answers what a cell shows
;;; (SHOWN-FOREST) and where an item it shows is stored (HOLDING-CELL). Putting an
;;; embed in a tree is in membership.lisp.

(defun embed-home-among (embed contexts monitors)
  "The cell EMBED shows, its context's of CONTEXTS for the monitor that stands for the one
of MONITORS it names (STANDING-MONITOR); NIL when the context or the monitor is not there."
  (let ((context (find (embed-context-id embed) contexts :key #'context-id :test #'equal))
        (monitor (find (embed-monitor-id embed) monitors :key #'monitor-id :test #'equal)))
    (and context monitor (context-cell context (standing-monitor monitor)))))

(defun embed-home (wm cell embed)
  "The home of EMBED, a leaf of CELL's tree: the cell of WM whose tree it shows
\(EMBED-HOME-AMONG). NIL when there is none, or it is CELL."
  (let ((home (embed-home-among embed (all-contexts wm) (wm-monitors wm))))
    (and (not (eq home cell)) home)))

(defun cell-to-embed (wm context &optional monitor-id)
  "The cell of CONTEXT that a new embed of it shows: the one for the monitor of MONITOR-ID
when WM has it, else for CONTEXT's last-monitor when that is connected, else for the
focused monitor."
  (let ((last (context-last-monitor context)))
    (context-cell context (or (monitor-by-id wm monitor-id)
                              (and last (monitor-output last) last)
                              (focused-monitor wm)))))

(defun embed-target (wm cell embed)
  "The tree EMBED, a leaf of CELL's tree, shows: its home's (EMBED-HOME), or NIL without
one."
  (let ((home (embed-home wm cell embed)))
    (and home (cell-tree home))))

(defun cell-shown-embeds (wm cell)
  "What each embed of CELL's tree shows there, an alist from embed to tree or NIL
(SHOWN-EMBEDS)."
  (shown-embeds (cell-tree cell) (cell-windows cell)
                (lambda (embed) (embed-target wm cell embed))))

(defun embed-caption (wm context-id monitor-id)
  "What WM calls an embed of the cell of the context CONTEXT-ID for the monitor
MONITOR-ID: the context's name, with the connector of the monitor whose cell it shows
\(STANDING-MONITOR) when several are connected."
  (let ((home (context-by-id wm context-id))
        (monitor (monitor-by-id wm monitor-id)))
    (format nil "~@[~A~]~@[ · ~A~]"
            (and home (context-name home))
            (and monitor
                 (several-connected-p wm)
                 (monitor-connector (standing-monitor monitor))))))

(defun item-caption (wm item)
  "What WM calls ITEM on a bar: a window's label, or for an embed its EMBED-CAPTION."
  (if (embedded-p item)
      (embed-caption wm (embedded-context-id item) (embedded-monitor-id item))
      (window-label item)))

(defun composed-tree (wm cell forest-of)
  "The tree CELL would show (SHOWN-TREE), were each cell's forest what FOREST-OF answers
for it."
  (let ((forest (funcall forest-of cell)))
    (shown-tree (car forest)
                (forest-windows forest)
                (lambda (embed)
                  (let ((home (embed-home wm cell embed)))
                    (and home (car (funcall forest-of home))))))))

(defun shown-forest (wm cell)
  "CELL's forest as WM shows it, what a plan of CELL is evaluated from: (tree .
floating), the tree with each embed replaced by what it shows of its home (SHOWN-TREE).
The same tree, EQ, until CELL's tree, its windows or a home's tree changes
\(REMEMBERED-TREE). Membership and edits read CELL-FOREST."
  (let* ((tree (cell-tree cell))
         (floating (cell-floating cell))
         (embeds (tree-embeds tree)))
    (cons (if embeds
              (remembered-tree cell
                               (list* tree
                                      (append (mapcar (lambda (embed)
                                                        (embed-target wm cell embed))
                                                      embeds)
                                              (floating-windows floating)))
                               (lambda () (composed-tree wm cell #'cell-forest)))
              tree)
          floating)))

(defun shown-forest-after (wm cell edits)
  "CELL's SHOWN-FOREST as it would be with each of EDITS, (cell . forest), stored."
  (flet ((forest-of (each)
           (or (cdr (assoc each edits :test #'eq)) (cell-forest each))))
    (cons (composed-tree wm cell #'forest-of)
          (cdr (forest-of cell)))))

(defun showing-embed (cell item &optional (wm *wm*))
  "The embed of CELL that shows ITEM, a window or container, or NIL for one CELL holds
itself, whatever its embeds hold, and for an ITEM of NIL."
  (and item
       (not (resolved-item (cell-tree cell) (cell-floating cell) item))
       (find-if (lambda (embed)
                  (let ((home (embed-home wm cell embed)))
                    (and home (item-in-tree (cell-tree home) item))))
                (tree-embeds (cell-tree cell)))))

(defun holding-cell (cell item &optional (wm *wm*))
  "The cell of WM whose stored trees hold ITEM, a window or container CELL shows: the home
of the embed that shows it (SHOWING-EMBED), else CELL."
  (let ((embed (showing-embed cell item wm)))
    (if embed (embed-home wm cell embed) cell)))

(defun embeds-focus-order (wm cell history)
  "The windows CELL's embeds hold at home, embed by embed, each home's by when HISTORY
last has them focused there, then in its tree's order."
  (loop for embed in (tree-embeds (cell-tree cell))
        for home = (embed-home wm cell embed)
        when home
          append (recent-first (tree-windows (cell-tree home))
                               (history-windows history home))))

(defun item-place (cell item &optional (wm *wm*))
  "Where the child that holds ITEM, an item CELL shows, is stored: (values cell item), the
item as that cell has it. What an embed shows is in its home, but for the target's root,
whose place is the embed's, in CELL."
  (let* ((embed (showing-embed cell item wm))
         (holder (if embed (embed-home wm cell embed) cell))
         (tree (cell-tree holder)))
    (if (and embed (same-item-p item tree))
        (values cell embed)
        (values holder (resolved-item tree (cell-floating holder) item)))))

(defun cell-holding-tree (cell item &optional (wm *wm*))
  "The stored tree that holds ITEM, which CELL shows (HOLDING-TREE): its float's item, a
container or ITEM itself, else the tree of its HOLDING-CELL, as for an ITEM of NIL."
  (let ((holder (holding-cell cell item wm)))
    (holding-tree (cell-tree holder) (cell-floating holder) item)))

(defun edit-holding-tree (cell item function &optional (wm *wm*))
  "Replace the tree that holds ITEM, which CELL shows (CELL-HOLDING-TREE), with the result
of calling FUNCTION on it, where it is stored; return the tree that holds ITEM then."
  (let ((holder (holding-cell cell item wm)))
    (if (holding-entry (cell-floating holder) item)
        (edit-floating holder (lambda (floating)
                                (with-entry floating item
                                  (lambda (entry)
                                    (reitem entry (funcall function (child-item entry)))))))
        (edit-tree holder function))
    (cell-holding-tree holder item wm)))

(defun fellow-windows (cell item &optional (wm *wm*))
  "The windows CELL shows of the tree that holds ITEM (CELL-HOLDING-TREE), ITEM's own
among them: an embed's less those CELL holds itself."
  (let ((holder (holding-cell cell item wm)))
    (remove-if-not (lambda (window) (eq holder (holding-cell cell window wm)))
                   (item-windows (cell-holding-tree cell item wm)))))
