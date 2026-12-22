;;;; libcairo: drawing into caller-owned memory.
;;;;
;;;; orrery draws chrome (ring strips, tab bars) with cairo's image surface
;;;; over memory the caller owns, and its toy text API. These are thin
;;;; bindings: no policy, no status handling; callers decide what a failure
;;;; means. Cairo reports failure as a status on a non-null object, so callers
;;;; read `cairo-surface-status` and `cairo-status`.

(in-package #:orrery.foreign)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (define-foreign-library libcairo
    (:linux (:or "libcairo.so.2" (:default "libcairo")))
    (t (:default "libcairo"))))
(use-foreign-library libcairo)

;;; Cairo takes doubles everywhere; CFFI's :double refuses integers. This
;;; type coerces any real, so integers can never reach a :double argument.
(define-foreign-type real-double ()
  ()
  (:actual-type :double)
  (:simple-parser real-double))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defmethod expand-to-foreign (value (type real-double))
    `(float ,value 1d0)))

;;; The runtime path, for calls that are not macroexpanded.
(defmethod translate-to-foreign (value (type real-double))
  (float value 1d0))

(defconstant +cairo-format-argb32+ 0)
(defconstant +cairo-status-success+ 0)
(defconstant +cairo-font-slant-normal+ 0)
(defconstant +cairo-font-weight-normal+ 0)
(defconstant +cairo-fill-rule-even-odd+ 1)

(defcstruct font-extents
  (ascent :double)
  (descent :double)
  (height :double)
  (max-x-advance :double)
  (max-y-advance :double))

(defcstruct text-extents
  (x-bearing :double)
  (y-bearing :double)
  (width :double)
  (height :double)
  (x-advance :double)
  (y-advance :double))

;;; Surfaces

(defcfun "cairo_format_stride_for_width" :int
  (pixel-format :int)
  (width :int))

(defcfun "cairo_image_surface_create_for_data" :pointer
  (data :pointer)
  (pixel-format :int)
  (width :int)
  (height :int)
  (stride :int))

(defcfun "cairo_surface_status" :int
  (surface :pointer))

(defcfun "cairo_surface_flush" :void
  (surface :pointer))

(defcfun "cairo_surface_destroy" :void
  (surface :pointer))

;;; Contexts

(defcfun "cairo_create" :pointer
  (surface :pointer))

(defcfun "cairo_status" :int
  (context :pointer))

(defcfun "cairo_destroy" :void
  (context :pointer))

(defcfun "cairo_save" :void
  (context :pointer))

(defcfun "cairo_restore" :void
  (context :pointer))

(defcfun "cairo_status_to_string" :string
  (status :int))

;;; Painting

(defcfun "cairo_set_source_rgba" :void
  (context :pointer)
  (red real-double)
  (green real-double)
  (blue real-double)
  (alpha real-double))

(defcfun "cairo_rectangle" :void
  (context :pointer)
  (x real-double)
  (y real-double)
  (width real-double)
  (height real-double))

(defcfun "cairo_fill" :void
  (context :pointer))

(defcfun "cairo_set_fill_rule" :void
  (context :pointer)
  (rule :int))

(defcfun "cairo_line_to" :void
  (context :pointer)
  (x real-double)
  (y real-double))

(defcfun "cairo_close_path" :void
  (context :pointer))

(defcfun "cairo_clip" :void
  (context :pointer))

(defcfun "cairo_translate" :void
  (context :pointer)
  (x real-double)
  (y real-double))

(defcfun "cairo_rotate" :void
  (context :pointer)
  (angle real-double))

;;; Toy text

(defcfun "cairo_select_font_face" :void
  (context :pointer)
  (family (:string :encoding :utf-8))
  (slant :int)
  (weight :int))

(defcfun "cairo_set_font_size" :void
  (context :pointer)
  (size real-double))

(defcfun "cairo_font_extents" :void
  (context :pointer)
  (extents :pointer))

(defun cairo-font-ascent-descent (context)
  "The ascent and descent, in doubles, of the current font of CONTEXT."
  (with-foreign-object (extents '(:struct font-extents))
    (cairo-font-extents context extents)
    (values (foreign-slot-value extents '(:struct font-extents) 'ascent)
            (foreign-slot-value extents '(:struct font-extents) 'descent))))

(defcfun "cairo_text_extents" :void
  (context :pointer)
  (text (:string :encoding :utf-8))
  (extents :pointer))

(defun cairo-ink-left-width (context text)
  "Where the ink of TEXT, in CONTEXT's current font, starts from the point it is
drawn at, and how wide it is, in doubles."
  (with-foreign-object (extents '(:struct text-extents))
    (cairo-text-extents context text extents)
    (values (foreign-slot-value extents '(:struct text-extents) 'x-bearing)
            (foreign-slot-value extents '(:struct text-extents) 'width))))

(defcfun "cairo_move_to" :void
  (context :pointer)
  (x real-double)
  (y real-double))

(defcfun "cairo_show_text" :void
  (context :pointer)
  (text (:string :encoding :utf-8)))
