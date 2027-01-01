(in-package #:orrery.wm)

;;; The chrome applier: the surfaces and buffers that show chrome items, and
;;; the requests that put them on screen. See design § Drawing and the render
;;; sequence. The model decides what to show (chrome-parts,
;;; chrome-operations); this file only carries the operations out. All its
;;; state belongs to the WM thread (ADR-002).

(defstruct chrome-surface
  "A wl_surface showing one chrome item. ITEM: the item it shows, what
chrome-operations sees as live. ROLE: its river_decoration_v1 (a ring or shadow
strip) or river_shell_surface_v1 (a tab bar or a selection outline strip). NODE: a
shell surface's river_node_v1, else nil. VIEWPORT: its wp_viewport, for the pad
dim when both viewport protocols are bound, else nil. BUFFER: the buffer it
shows. RETIRED: the buffers it showed before, which river has not released yet."
  item surface role node viewport buffer retired)

(defstruct buffer
  "A wl_buffer over its own shared-memory pool, or a single-pixel buffer, which
has no pool, memfd or mapping. FD and POINTER: the memfd and its mapping of
SIZE bytes. RELEASED-P: river sent release, so it no longer reads it. A handle
slot is nil once freed."
  proxy pool fd pointer size released-p)

(defmacro releasing ((var place) &body body)
  "Take PLACE's value into VAR, set PLACE to nil, and run BODY if the value was
non-nil: each handle is released at most once, also when BODY fails."
  `(let ((,var (shiftf ,place nil)))
     (when ,var ,@body)))

(defmacro on-failure ((&rest cleanup) &body body)
  "Run BODY and return its values. If BODY does not complete, an error or other
non-local exit, run CLEANUP as the exit passes."
  (let ((completed (gensym "COMPLETED")))
    `(let ((,completed nil))
       (unwind-protect (multiple-value-prog1 (progn ,@body) (setf ,completed t))
         (unless ,completed ,@cleanup)))))

;;; Buffers

(deftype chrome-side ()
  "A width or height a chrome buffer can have: cairo's image limit."
  '(integer 1 32767))

(defconstant +largest-pool+ (1- (expt 2 31))
  "The most bytes a wl_shm pool can hold: its size is a signed 32-bit int.")

(defun buffer-layout (item)
  "The (values width height stride size) of a buffer for what ITEM shows
\(CHROME-ITEM-SHOWN-BOX). Signal unless its width and height are chrome sides whose
stride and byte size fit the pool request's signed 32-bit arguments; the stride fits
when the size does."
  (destructuring-bind (width height) (cddr (chrome-item-shown-box item))
    (flet ((refuse ()
             (error "orrery: chrome ~S cannot be drawn at ~Sx~S."
                    (chrome-item-key item) width height)))
      (unless (and (typep width 'chrome-side) (typep height 'chrome-side))
        (refuse))
      (let ((stride (argb32-stride width)))
        (unless (and (plusp stride) (<= (* stride height) +largest-pool+))
          (refuse))
        (values width height stride (* stride height))))))

(defun shm-failure (call size)
  "Signal that the shared-memory CALL failed for a buffer of SIZE bytes. The
bindings expose no errno."
  (error "orrery: ~A failed for a chrome buffer of ~D bytes." call size))

(defun free-buffer (buffer)
  "Destroy BUFFER's wl_buffer and pool, unmap its memory and close its memfd,
clearing each slot as it goes: a second call frees nothing twice. An empty slot
is skipped, so a single-pixel buffer destroys its wl_buffer alone."
  (releasing (proxy (buffer-proxy buffer)) (wl-buffer-destroy proxy))
  (releasing (pool (buffer-pool buffer)) (wl-shm-pool-destroy pool))
  (releasing (address (buffer-pointer buffer)) (munmap address (buffer-size buffer)))
  (releasing (fd (buffer-fd buffer)) (%close fd)))

(defun single-pixel-item-p (wm item)
  "True when ITEM, a chrome item, is the pad dim and WM bound both wp_viewporter
and wp_single_pixel_buffer_manager_v1: only the dim takes a single-pixel buffer
and a viewport. Any other item, or either global absent, keeps wl_shm."
  (and item
       (eq :pad-dim (chrome-key-kind (chrome-item-key item)))
       (wm-viewporter wm)
       (wm-single-pixel-buffers wm)
       t))

(defun prepare-shared-buffer (wm item width height stride size)
  "A new wl_shm buffer for ITEM of the given layout: allocate shared memory,
create the pool and wl_buffer through WM's wl_shm, paint. On failure it frees
what it allocated and signals."
  (let ((buffer (make-buffer :size size)))
    (on-failure ((free-buffer buffer))
      (let ((fd (memfd-create "orrery-chrome" +mfd-cloexec+)))
        (when (minusp fd) (shm-failure "memfd_create" size))
        (setf (buffer-fd buffer) fd)
        (when (minusp (%ftruncate fd size)) (shm-failure "ftruncate" size))
        (let ((address (mmap (cffi:null-pointer) size (logior +prot-read+ +prot-write+)
                             +map-shared+ fd 0)))
          (when (map-failed-p address) (shm-failure "mmap" size))
          (setf (buffer-pointer buffer) address))
        (setf (buffer-pool buffer)
              (wl-shm-create-pool (wm-shm wm) (make-instance 'wl-shm-pool) fd size))
        (setf (buffer-proxy buffer)
              (wl-shm-pool-create-buffer (buffer-pool buffer) (make-instance 'wl-buffer)
                                         0 width height stride :argb8888))
        (destructuring-bind (left top) (subseq (chrome-item-shown-box item) 0 2)
          (paint (chrome-item-picture item) (buffer-pointer buffer) width height
                 (chrome-item-orientation item) left top (chrome-item-height item)))
        buffer))))

(defun prepare-single-pixel-buffer (wm item)
  "The pad dim's single-pixel buffer for ITEM: a wl_buffer from WM's
wp_single_pixel_buffer_manager_v1 in the premultiplied colour of ITEM's one
fill, with no shared memory, pool, mapping or descriptor."
  (let ((buffer (make-buffer)))
    (on-failure ((free-buffer buffer))
      (destructuring-bind (kind x y width height colour)
          (first (chrome-item-picture item))
        (declare (ignore kind x y width height))
        (multiple-value-bind (red green blue alpha) (premultiplied-rgba colour)
          (setf (buffer-proxy buffer)
                (wp-single-pixel-buffer-manager-v1-create-u32-rgba-buffer
                 (wm-single-pixel-buffers wm) (make-instance 'wl-buffer)
                 red green blue alpha))))
      buffer)))

(defun prepare-buffer (wm item)
  "A new buffer holding ITEM's picture: check its size, then give the pad dim,
when both wp_viewporter and wp_single_pixel_buffer_manager_v1 are bound, a
single-pixel buffer; otherwise allocate shared memory, create the wl_buffer
through WM's wl_shm and paint. Sends no rendering state. On failure it frees
what it allocated and signals."
  (multiple-value-bind (width height stride size) (buffer-layout item)
    (if (single-pixel-item-p wm item)
        (prepare-single-pixel-buffer wm item)
        (prepare-shared-buffer wm item width height stride size))))

(defun emit-buffer (chrome-surface buffer width height)
  "Show BUFFER, WIDTH by HEIGHT, on CHROME-SURFACE with the next render_finish:
set the viewport destination when the surface has a viewport and BUFFER is
non-nil, then attach, damage, sync_next_commit, commit, nothing between. With
BUFFER nil, a null attach and no damage: the surface unmaps with the frame. The
only sender of sync_next_commit, which river requires a commit to follow. Checks
its arguments before the first request; touches no slot."
  (unless (and (typep width 'chrome-side) (typep height 'chrome-side))
    (error "orrery: cannot emit a chrome buffer of ~Sx~S." width height))
  (when (and buffer (null (buffer-proxy buffer)))
    (error "orrery: cannot emit a freed chrome buffer."))
  (let* ((surface (chrome-surface-surface chrome-surface))
         (role (chrome-surface-role chrome-surface))
         (sync (etypecase role
                 (river-decoration-v1 #'river-decoration-v1-sync-next-commit)
                 (river-shell-surface-v1 #'river-shell-surface-v1-sync-next-commit))))
    (cond (buffer
           (let ((viewport (chrome-surface-viewport chrome-surface)))
             (when viewport
               (wp-viewport-set-destination viewport width height)))
           (wl-surface-attach surface (buffer-proxy buffer) 0 0)
           (wl-surface-damage surface 0 0 width height))
          (t
           (wl-surface-attach surface nil 0 0)))
    (funcall sync role)
    (wl-surface-commit surface)))

(defun emit-item (chrome-surface buffer item)
  "EMIT-BUFFER for BUFFER, or NIL, at the size ITEM shows."
  (destructuring-bind (width height) (cddr (chrome-item-shown-box item))
    (emit-buffer chrome-surface buffer width height)))

;;; Surfaces

(defun live-chrome-surfaces (wm)
  "The chrome-surfaces of WM's live table."
  (loop for chrome-surface being the hash-values of (wm-chrome wm)
        collect chrome-surface))

(defun chrome-surfaces (wm)
  "Every chrome-surface WM holds: the live ones, then the unmapped ones."
  (append (live-chrome-surfaces wm) (wm-unmapped wm)))

(defun live-chrome-items (wm)
  "The chrome items the live table of WM shows."
  (mapcar #'chrome-surface-item (live-chrome-surfaces wm)))

(defun free-retired (chrome-surface buffer)
  "Free BUFFER, one of CHROME-SURFACE's retired buffers, then drop it from the
list."
  (free-buffer buffer)
  (setf (chrome-surface-retired chrome-surface)
        (remove buffer (chrome-surface-retired chrome-surface))))

(defun destroy-chrome-surface (chrome-surface)
  "Destroy CHROME-SURFACE's node, role and viewport, then its wl_surface, then
free every buffer it holds, current and retired, released or not: nothing can
show them now. The viewport goes before the wl_surface it extends. Each handle
is released at most once, and the current buffer stays in its slot until its
free returns, so a failure leaves what is not yet released for a later call."
  (releasing (node (chrome-surface-node chrome-surface)) (river-node-v1-destroy node))
  (releasing (role (chrome-surface-role chrome-surface)) (wayland-destroy role))
  (releasing (viewport (chrome-surface-viewport chrome-surface))
    (wp-viewport-destroy viewport))
  (releasing (surface (chrome-surface-surface chrome-surface)) (wl-surface-destroy surface))
  (let ((buffer (chrome-surface-buffer chrome-surface)))
    (when buffer
      (free-buffer buffer)
      (setf (chrome-surface-buffer chrome-surface) nil)))
  (loop for buffer = (first (chrome-surface-retired chrome-surface))
        while buffer
        do (free-retired chrome-surface buffer)))

(defun destroy-listed-chrome (wm pick)
  "Destroy the chrome-surfaces on WM's unmapped list that PICK, a predicate,
accepts: a fixed snapshot of them, each in its own CALL-CONTAINED step. A
surface leaves the list only when its destroy returns; one that fails stays,
with the handles it has not released, is reported, and is not tried again in
this pass: the next render or teardown finishes it."
  (dolist (chrome-surface (remove-if-not pick (wm-unmapped wm)))
    (call-contained "chrome surface destroy"
                    (lambda ()
                      (destroy-chrome-surface chrome-surface)
                      (setf (wm-unmapped wm) (remove chrome-surface (wm-unmapped wm)))))))

(defun destroy-unmapped-chrome (wm)
  "Destroy the chrome-surfaces the last render unmapped (DESTROY-LISTED-CHROME);
one that fails stays listed for the next render."
  (destroy-listed-chrome wm (constantly t)))

(defun unlist-live-chrome (wm pick)
  "Move the live chrome-surfaces of WM that PICK accepts onto the unmapped list,
without unmapping them: the list cell is made first, and the list and the table
change without interrupts, so a surface is always in one of the two."
  (loop for key being the hash-keys of (wm-chrome wm) using (hash-value chrome-surface)
        when (funcall pick chrome-surface)
          do (let ((cell (list chrome-surface)))
               (sb-sys:without-interrupts
                 (setf (cdr cell) (wm-unmapped wm)
                       (wm-unmapped wm) cell)
                 ;; Removing the entry being visited is allowed during the iteration.
                 (remhash key (wm-chrome wm))))))

(defun window-chrome-p (chrome-surface window)
  "True when CHROME-SURFACE shows a ring or shadow strip of WINDOW."
  (let ((key (chrome-item-key (chrome-surface-item chrome-surface))))
    (and (member (chrome-key-kind key) '(:ring :shadow))
         (eq window (chrome-key-window key)))))

(defun destroy-window-chrome (wm window)
  "Destroy the ring and shadow strips of WINDOW, which river closed, live or
unmapped, without unmapping them first: river has taken the window off screen,
and a shadow, being its decoration, with it. Each live strip moves to the
unmapped list first (UNLIST-LIVE-CHROME), then the strips are destroyed as
DESTROY-LISTED-CHROME does."
  (flet ((strip-p (chrome-surface) (window-chrome-p chrome-surface window)))
    (unlist-live-chrome wm #'strip-p)
    (destroy-listed-chrome wm #'strip-p)))

(defun destroy-all-chrome (wm)
  "Destroy every chrome-surface of WM, live and unmapped, with its buffers: the
live ones move to the unmapped list, then all are destroyed as
DESTROY-LISTED-CHROME does. Teardown. A surface that fails stays listed."
  (unlist-live-chrome wm (constantly t))
  (destroy-listed-chrome wm (constantly t)))

(defun release-buffer (wm proxy)
  "River released the wl_buffer PROXY. A surface's current buffer is marked
released, to be freed when it is replaced; a retired one is freed. A proxy no
chrome-surface holds, its surface destroyed, is ignored."
  (dolist (chrome-surface (chrome-surfaces wm))
    (let ((current (chrome-surface-buffer chrome-surface))
          (retired (find proxy (chrome-surface-retired chrome-surface) :key #'buffer-proxy)))
      (cond ((and current (eq proxy (buffer-proxy current)))
             (return (setf (buffer-released-p current) t)))
            (retired
             (return (free-retired chrome-surface retired)))))))

;;; Applying operations. Each operation is a function of its own, recording
;;; last, and apply-chrome runs each in its own CALL-CONTAINED step: a failure
;;; is reported and the next operation proceeds. Until emit-buffer returns, an operation owns
;;; what it made, and a failure cleans that up: a create destroys the new
;;; surface, a draw removes its live item, then each frees the new buffer. When
;;; emit-buffer returns, the surface owns the buffer, by slot updates that
;;; cannot fail and come at once; a failure after that, or in a move, removes
;;; the item (unmap-chrome). Nothing here requests a render: a failed item is
;;; absent until the next render creates it again.

(defun record-chrome (wm chrome-surface item)
  "Record that CHROME-SURFACE shows ITEM in WM's live table. The last step of
every operation: the table never claims content that was not committed."
  (setf (chrome-surface-item chrome-surface) item
        (gethash (chrome-item-key item) (wm-chrome wm)) chrome-surface))

(defun place-chrome (chrome-surface item)
  "Send where CHROME-SURFACE, showing ITEM, goes: ITEM's origin (:window-below window
dx dy), for a shadow strip, is its decoration's offset from its window; (:screen x y),
moved by the box ITEM shows, its node's position."
  (destructuring-bind (kind &rest arguments) (chrome-item-origin item)
    (ecase kind
      (:window-below
       (destructuring-bind (window dx dy) arguments
         (declare (ignore window))
         (river-decoration-v1-set-offset (chrome-surface-role chrome-surface) dx dy)))
      (:screen (destructuring-bind (x y) arguments
                 (destructuring-bind (left top width height) (chrome-item-shown-box item)
                   (declare (ignore width height))
                   (river-node-v1-set-position (chrome-surface-node chrome-surface)
                                               (+ x left) (+ y top))))))))

(defun apply-input-region (wm chrome-surface item)
  "Give CHROME-SURFACE the input region ITEM asks for, its PRESS-BOXES: an empty
one for an item that takes no press, so pointer and touch pass through it to what
lies beneath. Called before the surface's commit, so the region and the picture
arrive in one transaction."
  (let ((region (wl-compositor-create-region (wm-compositor wm) (make-instance 'wl-region))))
    (loop for (x y width height) in (press-boxes item)
          do (wl-region-add region x y width height))
    (wl-surface-set-input-region (chrome-surface-surface chrome-surface) region)
    (wl-region-destroy region)))

(defun make-decoration (chrome-surface request window)
  "Make CHROME-SURFACE's wl_surface a decoration of WINDOW by REQUEST, river's
get_decoration_above or get_decoration_below. The role goes into its slot."
  (setf (chrome-surface-role chrome-surface)
        (funcall request (window-proxy window) (make-instance 'river-decoration-v1)
                 (chrome-surface-surface chrome-surface))))

(defun give-chrome-role (wm chrome-surface origin)
  "Give CHROME-SURFACE's wl_surface the role ORIGIN needs: a :window-below item
(a shadow strip) a decoration below its window; a :screen item (a ring strip, a
tab bar, a folded strip, a selection outline strip) a shell surface with a node,
and, for the pad dim when both viewport protocols are bound, a wp_viewport. The
last two get the input region their item asks for (APPLY-INPUT-REGION), set
before the surface's first commit. Each object goes into its slot as it is made."
  (let ((surface (chrome-surface-surface chrome-surface)))
    (ecase (first origin)
      (:window-below
       (make-decoration chrome-surface #'river-window-v1-get-decoration-below
                        (second origin))
       (apply-input-region wm chrome-surface (chrome-surface-item chrome-surface)))
      (:screen
       (let ((role (river-window-manager-v1-get-shell-surface
                    (wm-manager wm) (make-instance 'river-shell-surface-v1) surface)))
         (setf (chrome-surface-role chrome-surface) role
               (chrome-surface-node chrome-surface)
               (river-shell-surface-v1-get-node role (make-instance 'river-node-v1))))
       (let ((item (chrome-surface-item chrome-surface)))
         (when (single-pixel-item-p wm item)
           (setf (chrome-surface-viewport chrome-surface)
                 (wp-viewporter-get-viewport (wm-viewporter wm)
                                             (make-instance 'wp-viewport)
                                             surface))))
       (apply-input-region wm chrome-surface (chrome-surface-item chrome-surface))))))

(defun unmap-chrome (wm chrome-surface)
  "Take CHROME-SURFACE, which no live table entry names, off screen with the
frame by a null attach, and leave it on the unmapped list for the next render
to destroy. One that never committed a buffer was never on screen, and one
whose null attach fails may still show: each is destroyed at once."
  (let ((item (chrome-surface-item chrome-surface)))
    (cond ((chrome-surface-buffer chrome-surface)
           (on-failure ((destroy-chrome-surface chrome-surface))
             (emit-item chrome-surface nil item))
           (push chrome-surface (wm-unmapped wm)))
          (t
           (destroy-chrome-surface chrome-surface)))))

(defun remove-chrome (wm key)
  "Remove the live chrome item of KEY: its chrome-surface leaves the live table
and is unmapped (unmap-chrome)."
  (let ((chrome-surface (gethash key (wm-chrome wm))))
    (remhash key (wm-chrome wm))
    (unmap-chrome wm chrome-surface)))

(defun create-chrome (wm item)
  "Show ITEM on a new chrome-surface: prepare, create the surface and its role,
place, emit, record. On a failure before the commit the new surface and its
role are destroyed, then the new buffer freed; after it, the surface is
unmapped. The chrome-surface carries ITEM from the start, for its unmapping."
  (let ((buffer (prepare-buffer wm item))
        (chrome-surface (make-chrome-surface :item item)))
    (on-failure ((destroy-chrome-surface chrome-surface) (free-buffer buffer))
      (setf (chrome-surface-surface chrome-surface)
            (wl-compositor-create-surface (wm-compositor wm) (make-instance 'wl-surface)))
      (give-chrome-role wm chrome-surface (chrome-item-origin item))
      (place-chrome chrome-surface item)
      (emit-item chrome-surface buffer item))
    (setf (chrome-surface-buffer chrome-surface) buffer)
    (on-failure ((unmap-chrome wm chrome-surface))
      (record-chrome wm chrome-surface item))))

(defun replace-buffer (chrome-surface buffer)
  "Make BUFFER CHROME-SURFACE's current buffer and retire the old one, slot
updates that cannot fail; then free the old one if river has already released
it."
  (let ((old (shiftf (chrome-surface-buffer chrome-surface) buffer)))
    (when old
      (push old (chrome-surface-retired chrome-surface))
      (when (buffer-released-p old)
        (free-retired chrome-surface old)))))

(defun input-region-changed-p (chrome-surface item)
  "Whether ITEM asks for a different input region than CHROME-SURFACE carries:
other PRESS-BOXES, or another shown box, which the region moves with. A move alone
changes none, the boxes being surface-local, and neither does a press on another
window. A surface whose item is unrecorded was given its region when it was created,
so it needs none."
  (let ((old (chrome-surface-item chrome-surface)))
    (and old (not (and (equal (press-boxes old) (press-boxes item))
                       (equal (chrome-item-shown old) (chrome-item-shown item)))))))

(defun draw-chrome (wm item)
  "Show ITEM, whose picture, size or press changed, on its live chrome-surface:
prepare, give it ITEM's input region when that changed, place, emit, replace
the buffer, record. On a failure the live item is removed; before the commit
the new buffer is then freed, after it the surface owns it."
  (let* ((key (chrome-item-key item))
         (chrome-surface (gethash key (wm-chrome wm)))
         (buffer nil))
    (on-failure ((unwind-protect (remove-chrome wm key)
                   (when buffer (free-buffer buffer))))
      (setf buffer (prepare-buffer wm item))
      (when (input-region-changed-p chrome-surface item)
        (apply-input-region wm chrome-surface item))
      (place-chrome chrome-surface item)
      (emit-item chrome-surface buffer item))
    (on-failure ((remove-chrome wm key))
      (replace-buffer chrome-surface buffer)
      (record-chrome wm chrome-surface item))))

(defun move-chrome (wm item)
  "Move ITEM's live chrome-surface to ITEM's origin, and record ITEM. On a
failure the live item is removed."
  (let ((chrome-surface (gethash (chrome-item-key item) (wm-chrome wm))))
    (on-failure ((remove-chrome wm (chrome-item-key item)))
      (place-chrome chrome-surface item)
      (record-chrome wm chrome-surface item))))

(defun operation-key (kind argument)
  "The chrome key the operation (KIND ARGUMENT) acts on."
  (if (eq kind :destroy) argument (chrome-item-key argument)))

(defun apply-chrome (wm operations)
  "Carry out OPERATIONS, from chrome-operations, in order, each in its own
CALL-CONTAINED step, its cleanup included: one that fails is reported, naming
the operation and the kind of its key, and the next proceeds."
  (dolist (operation operations)
    (destructuring-bind (kind argument) operation
      (call-contained
       (format nil "chrome operation ~S on ~S" kind
               (chrome-key-kind (operation-key kind argument)))
       (lambda ()
         (ecase kind
           (:destroy (remove-chrome wm argument))
           (:create (create-chrome wm argument))
           (:move (move-chrome wm argument))
           (:draw (draw-chrome wm argument))))))))

(defun raise-chrome (wm key)
  "Put the live chrome surface of KEY on top, above every node raised before
it. A key with no live surface is skipped."
  (let ((chrome-surface (gethash key (wm-chrome wm))))
    (when chrome-surface
      (river-node-v1-place-top (chrome-surface-node chrome-surface)))))
