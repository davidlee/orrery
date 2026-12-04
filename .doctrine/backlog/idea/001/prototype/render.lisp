;;;; PROTOTYPE: WM-drawn chrome on river. Off the books; not part of orrery.
;;;;
;;;; Three ways to put pixels on screen from the WM client, all synchronised
;;;; with the render sequence (applied atomically at render_finish):
;;;;
;;;;   1. focus rect      river_window_v1.set_borders   compositor draws; no buffers
;;;;   2. tab bar         river_shell_surface_v1 + node  our pixels, placed anywhere
;;;;   3. selection frame river_shell_surface_v1 + node  our pixels, input passes through
;;;;
;;;; Pixels: wl_shm buffers (memfd + mmap), drawn with cairo (toy text API).
;;;;
;;;; Load after orrery, with CAIRO_LIB naming libcairo.so.2 if the loader
;;;; can't find it by soname.

(defpackage #:orrery.proto
  (:use #:cl #:cffi #:orrery.model)
  (:local-nicknames (#:wl #:com.andrewsoutar.cl-wayland-client.protocol/wayland)
                    (#:rwm #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1)
                    (#:wm #:orrery.wm)))

(in-package #:orrery.proto)

;;; --- cairo: the dozen calls we need -------------------------------------

(define-foreign-library libcairo
  (:linux (:or "libcairo.so.2" "libcairo.so")))

(let ((path (uiop:getenv "CAIRO_LIB")))
  (if path
      (load-foreign-library path)
      (use-foreign-library libcairo)))

;;; A double that accepts any real: cairo takes doubles everywhere.
(define-foreign-type real-double () () (:actual-type :double) (:simple-parser real))
(defmethod expand-to-foreign (value (type real-double)) `(float ,value 1d0))

(defcfun "cairo_image_surface_create_for_data" :pointer
  (data :pointer) (format :int) (width :int) (height :int) (stride :int))
(defcfun "cairo_surface_flush" :void (surface :pointer))
(defcfun "cairo_surface_destroy" :void (surface :pointer))
(defcfun "cairo_create" :pointer (surface :pointer))
(defcfun "cairo_destroy" :void (cr :pointer))
(defcfun "cairo_set_operator" :void (cr :pointer) (op :int))
(defcfun "cairo_set_source_rgba" :void (cr :pointer) (r real) (g real) (b real) (a real))
(defcfun "cairo_paint" :void (cr :pointer))
(defcfun "cairo_rectangle" :void (cr :pointer) (x real) (y real) (w real) (h real))
(defcfun "cairo_fill" :void (cr :pointer))
(defcfun "cairo_set_line_width" :void (cr :pointer) (w real))
(defcfun "cairo_stroke" :void (cr :pointer))
(defcfun "cairo_select_font_face" :void (cr :pointer) (family :string) (slant :int) (weight :int))
(defcfun "cairo_set_font_size" :void (cr :pointer) (size real))
(defcfun "cairo_move_to" :void (cr :pointer) (x real) (y real))
(defcfun "cairo_show_text" :void (cr :pointer) (text :string))
(defcfun "cairo_save" :void (cr :pointer))
(defcfun "cairo_restore" :void (cr :pointer))
(defcfun "cairo_clip" :void (cr :pointer))

(defconstant +cairo-argb32+ 0)
(defconstant +cairo-operator-source+ 1)

;;; --- libc: anonymous shared memory ---------------------------------------

(defcfun "memfd_create" :int (name :string) (flags :uint))
(defcfun ("ftruncate" %ftruncate) :int (fd :int) (len :long))
(defcfun "mmap" :pointer (addr :pointer) (len :size) (prot :int) (flags :int) (fd :int) (offset :long))
(defcfun "munmap" :int (addr :pointer) (len :size))
(defcfun ("close" %close) :int (fd :int))

(defconstant +mfd-cloexec+ 1)
(defconstant +prot-rw+ 3)
(defconstant +map-shared+ 1)

;;; --- a buffer: one wl_buffer over one memfd mapping ---------------------

(defstruct buffer proxy pool fd data size width height)

(defun make-shm-buffer (shm width height)
  "A WIDTH x HEIGHT ARGB8888 wl_buffer backed by a fresh memfd."
  (let* ((stride (* 4 width))
         (size (* stride height))
         (fd (memfd-create "orrery-chrome" +mfd-cloexec+)))
    (assert (>= fd 0))
    (assert (zerop (%ftruncate fd size)))
    (let* ((data (mmap (null-pointer) size +prot-rw+ +map-shared+ fd 0))
           (pool (wl:wl-shm-create-pool shm (make-instance 'wl:wl-shm-pool) fd size))
           (proxy (wl:wl-shm-pool-create-buffer pool (make-instance 'wl:wl-buffer)
                                                0 width height stride 0))) ; 0 = argb8888
      (make-buffer :proxy proxy :pool pool :fd fd :data data :size size
                   :width width :height height))))

(defun free-buffer (buffer)
  (wl:wl-buffer-destroy (buffer-proxy buffer))
  (wl:wl-shm-pool-destroy (buffer-pool buffer))
  (munmap (buffer-data buffer) (buffer-size buffer))
  (%close (buffer-fd buffer)))

(defun call-with-cairo (buffer function)
  "Call FUNCTION with a cairo context drawing into BUFFER."
  (let* ((surface (cairo-image-surface-create-for-data
                   (buffer-data buffer) +cairo-argb32+
                   (buffer-width buffer) (buffer-height buffer) (* 4 (buffer-width buffer))))
         (cr (cairo-create surface)))
    (unwind-protect (funcall function cr)
      (cairo-destroy cr)
      (cairo-surface-flush surface)
      (cairo-surface-destroy surface))))

;;; --- a chrome surface: a shell surface, its node, its current picture ----
;;;
;;; Redrawn only when its (width height content-key) changes; moved every
;;; render. The previous buffer is freed on the next redraw: river may still
;;; be reading it until the synced commit lands.

(defstruct (chrome (:constructor %make-chrome)) surface shell node buffer key)

(defun make-chrome (wm &key (input-p t))
  (let* ((surface (wl:wl-compositor-create-surface (wm::wm-compositor wm)
                                                   (make-instance 'wl:wl-surface)))
         (shell (rwm:river-window-manager-v1-get-shell-surface
                 (wm:wm-manager wm) (make-instance 'rwm:river-shell-surface-v1) surface))
         (node (rwm:river-shell-surface-v1-get-node shell (make-instance 'rwm:river-node-v1))))
    (unless input-p
      ;; An empty input region: pointer events go to the windows below.
      (let ((region (wl:wl-compositor-create-region (wm::wm-compositor wm)
                                                    (make-instance 'wl:wl-region))))
        (wl:wl-surface-set-input-region surface region)
        (wl:wl-region-destroy region)))
    (%make-chrome :surface surface :shell shell :node node)))

(defun chrome-show (wm chrome rect key draw)
  "Put CHROME at RECT. When the size or KEY changed, redraw with DRAW, called
with a cairo context, width and height. Rendering state: call in a render
sequence."
  (let ((width (rect-width rect))
        (height (rect-height rect)))
    (unless (equal (chrome-key chrome) (list width height key))
      (let ((old (chrome-buffer chrome))
            (new (make-shm-buffer (wm::wm-shm wm) width height)))
        (call-with-cairo new (lambda (cr) (funcall draw cr width height)))
        (rwm:river-shell-surface-v1-sync-next-commit (chrome-shell chrome))
        (wl:wl-surface-attach (chrome-surface chrome) (buffer-proxy new) 0 0)
        (wl:wl-surface-damage-buffer (chrome-surface chrome) 0 0 width height)
        (wl:wl-surface-commit (chrome-surface chrome))
        (when old (free-buffer old))
        (setf (chrome-buffer chrome) new
              (chrome-key chrome) (list width height key))))
    (rwm:river-node-v1-set-position (chrome-node chrome) (rect-x rect) (rect-y rect))
    (rwm:river-node-v1-place-top (chrome-node chrome))))

(defun chrome-hide (chrome)
  "Take CHROME off screen: commit a null buffer."
  (when (chrome-key chrome)
    (rwm:river-shell-surface-v1-sync-next-commit (chrome-shell chrome))
    (wl:wl-surface-attach (chrome-surface chrome) nil 0 0)
    (wl:wl-surface-commit (chrome-surface chrome))
    (setf (chrome-key chrome) nil)))

;;; --- pictures: pure drawing over a cairo context --------------------------

(defun rgb (cr hex &optional (alpha 1d0))
  (cairo-set-source-rgba cr
                         (/ (ldb (byte 8 16) hex) 255d0)
                         (/ (ldb (byte 8 8) hex) 255d0)
                         (/ (ldb (byte 8 0) hex) 255d0)
                         alpha))

(defun draw-tabs (titles active)
  "A picture: one tab per title, the ACTIVEth highlighted."
  (lambda (cr width height)
    (rgb cr #x1d2021) (cairo-paint cr)
    (let ((tab-width (/ width (max 1 (length titles)))))
      (loop for title in titles
            for i from 0
            for x = (* i tab-width)
            do (rgb cr (if (eql i active) #x458588 #x3c3836))
               (cairo-rectangle cr (+ x 1) 1 (- tab-width 2) (- height 2))
               (cairo-fill cr)
               (cairo-save cr)
               (cairo-rectangle cr (+ x 6) 0 (- tab-width 12) height)
               (cairo-clip cr)
               (rgb cr #xebdbb2)
               (cairo-select-font-face cr *tab-font* 0 (if (eql i active) 1 0))
               (cairo-set-font-size cr (* 0.6d0 height))
               (cairo-move-to cr (+ x 8) (* 0.72d0 height))
               (cairo-show-text cr (or title "?"))
               (cairo-restore cr)))))

(defun draw-frame (thickness hex)
  "A picture: a hollow frame THICKNESS wide; the inside stays transparent."
  (lambda (cr width height)
    (cairo-set-operator cr +cairo-operator-source+)
    (cairo-set-source-rgba cr 0d0 0d0 0d0 0d0) (cairo-paint cr)
    (rgb cr hex 0.9d0)
    (cairo-set-line-width cr (float thickness 1d0))
    (let ((half (/ thickness 2d0)))
      (cairo-rectangle cr half half (- width thickness) (- height thickness)))
    (cairo-stroke cr)))

;;; --- titles: river sends them; orrery doesn't keep them yet ---------------

(defvar *titles* (make-hash-table :test #'eq) "window proxy -> title")

(defmethod rwm:river-window-v1-title :after ((proxy rwm:river-window-v1) title)
  (setf (gethash proxy *titles*) title))

(defun window-title (window)
  (gethash (wm:window-proxy window) *titles*))

;;; --- a tabbed rule: overlay below a reserved strip ------------------------
;;;
;;; The rule reserves the bar's height. The bar is drawn from outside the
;;; rule, so the strip's rect is reconstructed below from the active tile.

(defparameter *bar-height* 22)
(defparameter *tab-font* "Hasklug Nerd Font Propo"
  "Placeholder; the flake pins it via FONTCONFIG_FILE.")

(defun tabbed (children params rect active)
  (overlay children params
           (rect (rect-x rect) (+ (rect-y rect) *bar-height*)
                 (rect-width rect) (max 0 (- (rect-height rect) *bar-height*)))
           active))
(setf (rule-traits 'tabbed) (rule-traits 'overlay))

;;; --- what to draw, from the tree and plan ---------------------------------

(defun containers (tree)
  "Every container in TREE, depth first."
  (cons tree (loop for child in (container-children tree)
                   when (container-p (child-item child))
                     append (containers (child-item child)))))

(defun visible-placement (plan window)
  (let ((placed (plan-placement plan window)))
    (and placed (placement-visible-p placed) placed)))

(defun tab-bars (tree plan)
  "((container bar-rect titles active-index) ...) for each tabbed container
whose visible child is a window."
  (loop for container in (containers tree)
        when (eq (container-rule container) 'tabbed)
          append (let* ((windows (mapcar #'child-item (container-children container)))
                        (active (position-if (lambda (w)
                                               (and (not (container-p w))
                                                    (visible-placement plan w)))
                                             windows)))
                   (when active
                     (let ((tile (placement-rect (plan-placement plan (nth active windows)))))
                       (list (list container
                                   (rect (rect-x tile) (- (rect-y tile) *bar-height*)
                                         (rect-width tile) *bar-height*)
                                   (mapcar (lambda (w) (if (container-p w) "[…]" (window-title w)))
                                           windows)
                                   active)))))))

(defun bounding-rect (rects)
  (let ((x0 (reduce #'min rects :key #'rect-x))
        (y0 (reduce #'min rects :key #'rect-y))
        (x1 (reduce #'max rects :key (lambda (r) (+ (rect-x r) (rect-width r)))))
        (y1 (reduce #'max rects :key (lambda (r) (+ (rect-y r) (rect-height r))))))
    (rect x0 y0 (- x1 x0) (- y1 y0))))

(defparameter *selection* nil
  "Stand-in for IDE-004's per-seat selection: :container frames the focused
window's container; nil draws nothing.")

(defun selection-rect (tree plan focused)
  "The bounding rect of the visible windows in FOCUSED's container."
  (let ((container (and focused (tree-container-of tree focused))))
    (when container
      (let ((rects (loop for window in (tree-windows container)
                         for placed = (visible-placement plan window)
                         when placed collect (placement-rect placed))))
        (when rects (bounding-rect rects))))))

;;; --- the render extra ------------------------------------------------------

(defvar *bars* (make-hash-table :test #'eq) "container -> chrome")
(defvar *frame* nil)

(defun focus-borders (wm plan focused)
  "Focus rect: river draws it."
  (loop for (window . nil) in plan
        do (if (eq window focused)
               (rwm:river-window-v1-set-borders (wm:window-proxy window)
                                                '(:top :bottom :left :right) 2
                                                #xd79921ff #x99999999 #x21212121 #xffffffff)
               (rwm:river-window-v1-set-borders (wm:window-proxy window)
                                                '(:top :bottom :left :right) 1
                                                #x50505050 #x50505050 #x50505050 #xffffffff))))

(defun render-chrome (wm)
  (let* ((cell (wm:current-cell wm))
         (tree (wm:cell-tree cell))
         (plan (wm:cell-plan cell))
         (focused (wm:seat-focus (wm::primary-seat wm)))
         (bars (tab-bars tree plan))
         (seen '()))
    (focus-borders wm plan focused)
    (loop for (container rect titles active) in bars
          for chrome = (or (gethash container *bars*)
                           (setf (gethash container *bars*) (make-chrome wm)))
          do (push container seen)
             (chrome-show wm chrome rect (list titles active) (draw-tabs titles active)))
    (maphash (lambda (container chrome)
               (unless (member container seen) (chrome-hide chrome)))
             *bars*)
    (let ((rect (and (eq *selection* :container) (selection-rect tree plan focused))))
      (if rect
          (progn
            (unless *frame* (setf *frame* (make-chrome wm :input-p nil)))
            (chrome-show wm *frame* rect :frame (draw-frame 4 #xb16286)))
          (when *frame* (chrome-hide *frame*))))))

(defun enable ()
  (pushnew 'render-chrome wm::*render-extras*))
