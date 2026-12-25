;;;; Styles: rings, styles, colours and the derived values the layout reads.
;;;; See design § Style.

(in-package #:orrery.model)

;; defined in attributes.lisp, after this file
(declaim (ftype function attribute-key-p attribute-string-p))

;;; Rings

(defstruct (ring (:constructor %make-ring (width focused unfocused reserved-p))
                 (:copier nil))
  "One band of chrome around a window. Immutable: make one with
`make-ring`. Readers return the stored values."
  (width 0 :type (integer 0) :read-only t)
  (focused 0 :type (unsigned-byte 32) :read-only t)
  (unfocused 0 :type (unsigned-byte 32) :read-only t)
  (reserved-p t :type boolean :read-only t))

;;; Styles

(defstruct (style (:constructor %make-style
                      (inner-gap padding rings bar-height title-bars
                       tab-focused tab-active tab-inactive
                       bar-focused bar-active bar-inactive bar-minimised
                       bar-border
                       font-family font-size selection-width
                       selection-colour split-width split-colour
                       pad-dim float-offset float-margin
                       float-shadow inner-border outer-border
                       container-border embed-border nested-gap
                       strip-centre strip-centre-fitting
                       title-badge layout-icons icon-size pinned
                       classified))
                  (:copier nil))
  "Chrome sizes, colours and fonts. Immutable: make one with `make-style`
or `style-with`. Readers return the stored values, which are shared with
the style and must not be modified."
  (inner-gap 0 :read-only t)
  (padding '(0 0 0 0) :read-only t)
  (rings '() :read-only t)
  (bar-height 0 :read-only t)
  (title-bars nil :read-only t)
  (tab-focused nil :read-only t)
  (tab-active nil :read-only t)
  (tab-inactive nil :read-only t)
  (bar-focused nil :read-only t)
  (bar-active nil :read-only t)
  (bar-inactive nil :read-only t)
  (bar-minimised nil :read-only t)
  (bar-border 0 :read-only t)
  (font-family nil :read-only t)
  (font-size 0 :read-only t)
  (selection-width 0 :read-only t)
  (selection-colour 0 :read-only t)
  (split-width 0 :read-only t)
  (split-colour 0 :read-only t)
  (pad-dim 0 :read-only t)
  (float-offset '(16 16) :read-only t)
  (float-margin 32 :read-only t)
  (float-shadow '((3 6) #x00000014) :read-only t)
  (inner-border nil :read-only t)
  (outer-border nil :read-only t)
  (container-border 0 :read-only t)
  (embed-border nil :read-only t)
  (nested-gap nil :read-only t)
  (strip-centre :never :read-only t)
  (strip-centre-fitting nil :read-only t)
  (title-badge nil :read-only t)
  (layout-icons '() :read-only t)
  (icon-size nil :read-only t)
  (pinned '() :read-only t)
  (classified '() :read-only t))

;;; A context's own settings: its style changes, a plist STYLE-WITH takes, over
;;; the global style. One it does not give follows that style.

(alexandria:define-constant +context-style-keys+ '(:inner-gap :nested-gap :title-bars)
  :test #'equal
  :documentation "The settings a context may have its own value for.")

;;; Checks. Each returns the value to store, or signals an error naming
;;; the slot and the value.

(defun bad-value (slot value expected)
  "Signal an error: the value VALUE given for SLOT is not EXPECTED."
  (error "~S must be ~A, not ~S" slot expected value))

(defun colour (designator)
  "The colour DESIGNATOR as an integer #xRRGGBBAA. A designator is an
integer in [0, #xFFFFFFFF], taken as given; or a string \"#rrggbb\"
(alpha ff) or \"#rrggbbaa\", with hex digits in either case. Any other
value signals an error."
  (flet ((hex-p (string)
           (every (lambda (char) (digit-char-p char 16)) (subseq string 1))))
    (cond ((typep designator '(integer 0 #xFFFFFFFF)) designator)
          ((and (stringp designator)
                (member (length designator) '(7 9))
                (char= #\# (char designator 0))
                (hex-p designator))
           (let ((rgba (parse-integer designator :start 1 :radix 16)))
             (if (= 7 (length designator)) (+ (* rgba 256) 255) rgba)))
          (t (bad-value 'colour designator
                        "an integer in [0, #xFFFFFFFF] or a string \"#rrggbb[aa]\"")))))

(defun premultiplied-rgba (colour)
  "COLOUR, an integer #xRRGGBBAA, as the premultiplied channels of a
single-pixel buffer: (values r g b a), each a 32-bit integer. Each colour
channel is scaled by alpha, rounded half up, then each 8-bit value, alpha
included, is repeated across its 32-bit channel."
  (flet ((premultiply (channel alpha)
           (floor (+ (* channel alpha) 127) 255))
         (spread (value)
           (* value #x01010101)))
    (let ((alpha (ldb (byte 8 0) colour)))
      (flet ((channel (offset)
               (spread (premultiply (ldb (byte 8 offset) colour) alpha))))
        (values (channel 24) (channel 16) (channel 8) (spread alpha))))))

(defun hsl (r g b)
  "The hue in degrees, saturation and lightness, each in [0, 1], of the
channels R G B, each in [0, 1]."
  (let* ((high (max r g b)) (low (min r g b))
         (chroma (- high low)) (lightness (/ (+ high low) 2)))
    (values (if (zerop chroma)
                0
                (* 60 (mod (cond ((= high r) (/ (- g b) chroma))
                                 ((= high g) (+ 2 (/ (- b r) chroma)))
                                 (t (+ 4 (/ (- r g) chroma))))
                           6)))
            (if (zerop chroma) 0 (/ chroma (- 1 (abs (- (* 2 lightness) 1)))))
            lightness)))

(defun rgb (hue saturation lightness)
  "The channels r g b, each in [0, 1], of HUE in degrees, SATURATION and
LIGHTNESS."
  (let* ((chroma (* saturation (- 1 (abs (- (* 2 lightness) 1)))))
         (sector (/ hue 60))
         (middle (* chroma (- 1 (abs (- (mod sector 2) 1)))))
         (low (- lightness (/ chroma 2))))
    (destructuring-bind (r g b)
        (case (floor sector)
          (0 (list chroma middle 0)) (1 (list middle chroma 0))
          (2 (list 0 chroma middle)) (3 (list 0 middle chroma))
          (4 (list middle 0 chroma)) (t (list chroma 0 middle)))
      (values (+ r low) (+ g low) (+ b low)))))

(defun shaded (colour &key (step 1/5) (saturation 6/5))
  "COLOUR, #xRRGGBBAA, set apart from itself and still of its hue: its HSL
lightness STEP darker where that leaves at least STEP, else STEP lighter, and
its saturation scaled by SATURATION, no higher than full. Alpha is kept."
  (flet ((channel (offset) (/ (ldb (byte 8 offset) colour) 255)))
    (multiple-value-bind (h s l) (hsl (channel 24) (channel 16) (channel 8))
      (multiple-value-bind (r g b) (rgb h (min 1 (* s saturation))
                                        (if (>= l (* 2 step)) (- l step) (+ l step)))
        (flet ((byte-of (value) (round (* value 255))))
          (logior (ash (byte-of r) 24) (ash (byte-of g) 16) (ash (byte-of b) 8)
                  (ldb (byte 8 0) colour)))))))

(defun checked-count (slot value)
  "VALUE, which must be a non-negative integer, given for SLOT."
  (if (typep value '(integer 0))
      value
      (bad-value slot value "a non-negative integer")))

(defun checked-container-border (value)
  "VALUE, given for :container-border, as a width: T stands for 1, NIL for 0."
  (case value
    ((t) 1)
    ((nil) 0)
    (t (if (typep value '(integer 0))
           value
           (bad-value :container-border value
                      "a non-negative integer, t or nil")))))

(defun checked-boolean (slot value)
  "VALUE, which must be T or NIL, given for SLOT."
  (if (typep value 'boolean)
      value
      (bad-value slot value "t or nil")))

(defun checked-colour (slot value)
  "The colour designator VALUE given for SLOT, as an integer."
  (handler-case (colour value)
    (error () (bad-value slot value "a colour designator"))))

(defun checked-colour-pair (slot value)
  "VALUE, given for SLOT, as a fresh list of two colour integers, or nil."
  (cond ((null value) nil)
        ((and (alexandria:proper-list-p value) (= 2 (length value)))
         (mapcar (lambda (designator) (checked-colour slot designator)) value))
        (t (bad-value slot value "nil or a list of two colour designators"))))

(defun checked-padding (value)
  "VALUE, given for :padding, as a fresh list of four integers."
  (if (and (alexandria:proper-list-p value) (= 4 (length value)) (every #'integerp value))
      (copy-list value)
      (bad-value :padding value "a list of four integers")))

(defun checked-rings (value)
  "VALUE, given for :rings, as a fresh list of rings, reserved before unreserved."
  (unless (and (alexandria:proper-list-p value) (every #'ring-p value))
    (bad-value :rings value "a list of rings"))
  (let ((first-unreserved (position nil value :key #'ring-reserved-p)))
    (when (and first-unreserved
               (find t value :key #'ring-reserved-p :start first-unreserved))
      (bad-value :rings value "reserved rings before unreserved ones")))
  (copy-list value))

(defun checked-title-badge (value)
  "VALUE, given for :title-badge, as a fresh string, or nil."
  (cond ((null value) nil)
        ((stringp value) (copy-seq value))
        (t (bad-value :title-badge value "nil or a string"))))

(defun checked-layout-icons (value)
  "VALUE, given for :layout-icons, as a fresh plist of rule and icon: a glyph,
a string, or a drawn icon (IMP-218)."
  (unless (and (alexandria:proper-list-p value) (evenp (length value))
               (loop for (rule icon) on value by #'cddr
                     always (and rule (symbolp rule)
                                 (or (stringp icon) (icon-p icon)))))
    (bad-value :layout-icons value "a plist of rule and string or icon"))
  (copy-list value))

(defun checked-pinned (value)
  "VALUE, given for :pinned, as a fresh plist of style changes. It may not
change :pinned or :classified, nor a setting a context has its own value for."
  (unless (and (alexandria:proper-list-p value) (evenp (length value)))
    (bad-value :pinned value "a plist of style changes"))
  (loop for key in value by #'cddr
        when (member key (list* :pinned :classified +context-style-keys+))
          do (bad-value :pinned value
                        (format nil "changes to any setting but ~S" key)))
  (when value
    (handler-case (apply #'make-style value)
      (error (e) (bad-value :pinned value (format nil "valid style changes (~A)" e)))))
  (copy-list value))

(defun checked-plist (slot value check-for)
  "VALUE, given for SLOT, as a fresh plist, no key given twice. CHECK-FOR
answers the check of a key's value, a function of key and value, or NIL for a
key SLOT does not take."
  (unless (and (alexandria:proper-list-p value) (evenp (length value)))
    (bad-value slot value "a plist"))
  (loop with seen = '()
        for (key given) on value by #'cddr
        for check = (funcall check-for key)
        unless check do (bad-value slot value (format nil "a plist without ~S" key))
        when (member key seen) do (bad-value slot value "a plist with no key twice")
        do (push key seen)
        append (list key (funcall check key given))))

(defun checked-sides (slot value)
  "VALUE, given for SLOT, as the colours of a border or ring: a fresh plist
of :focused and :unfocused, either left out."
  (checked-plist slot value
                 (lambda (side)
                   (and (member side '(:focused :unfocused)) #'checked-colour))))

(defun checked-ring-sides (slot value)
  "VALUE, given for SLOT, as a fresh list of ring colours, innermost first,
each CHECKED-SIDES or NIL."
  (unless (alexandria:proper-list-p value)
    (bad-value slot value "a list of ring colours"))
  (mapcar (lambda (sides) (checked-sides slot sides)) value))

(defun checked-change-pair (slot value)
  "VALUE, given for SLOT, as a colour pair. A change takes no colour away, so
NIL is refused."
  (or (checked-colour-pair slot value)
      (bad-value slot value "a list of two colour designators")))

(alexandria:define-constant +pair-keys+
    '(:bar-focused :bar-active :bar-inactive :bar-minimised
      :tab-focused :tab-active :tab-inactive)
  :test #'equal
  :documentation "The bar and tab colour pairs, the changes a container takes.")

(defun change-check (key)
  "The check of the value a classified entry gives for KEY, or NIL where an
entry may not give KEY."
  (if (member key +pair-keys+)
      #'checked-change-pair
      (case key
        ((:inner-border :outer-border) #'checked-sides)
        (:rings #'checked-ring-sides)
        (:float-shadow #'checked-colour)
        (:rises #'checked-boolean))))

(defun checked-entry (entry)
  "ENTRY of :classified, ((name value) . changes), as a fresh copy: the name a
lowercased string, the colours integers."
  (handler-case
      (destructuring-bind ((name value) &rest changes) entry
        (let ((name (string-downcase (the (or symbol string) name))))
          (unless (attribute-key-p name)
            (bad-value :name name "an attribute key"))
          (unless (attribute-string-p value)
            (bad-value :value value "an attribute string"))
          (cons (list name (copy-seq value))
                (checked-plist :changes changes #'change-check))))
    (error (e)
      (bad-value :classified entry (format nil "a valid entry (~A)" e)))))

(defun checked-classified (value)
  "VALUE, given for :classified, as a fresh list of checked entries."
  (unless (alexandria:proper-list-p value)
    (bad-value :classified value "a list of entries"))
  (mapcar #'checked-entry value))

(defun checked-font-family (value)
  "VALUE, given for :font-family, as a fresh string, or nil."
  (cond ((null value) nil)
        ((stringp value) (copy-seq value))
        (t (bad-value :font-family value "nil or a string"))))

(defun checked-float-offset (value)
  "VALUE, given for :float-offset, as a fresh list of two integers, either
sign."
  (if (and (alexandria:proper-list-p value)
           (= 2 (length value))
           (every #'integerp value))
      (copy-list value)
      (bad-value :float-offset value "a list of two integers")))

(defun checked-float-shadow (value)
  "VALUE, given for :float-shadow, as nil or a fresh (offsets colour) list:
OFFSETS a non-empty proper list of positive integers, COLOUR an integer."
  (cond ((null value) nil)
        ((and (alexandria:proper-list-p value)
              (= 2 (length value))
              (alexandria:proper-list-p (first value))
              (plusp (length (first value)))
              (every (lambda (n) (and (integerp n) (plusp n)))
                     (first value)))
         (list (copy-list (first value))
               (checked-colour :float-shadow (second value))))
        (t (bad-value :float-shadow value
                      "nil or a list of (positive-integer offsets) colour"))))

;;; Constructors

(defun checked-border (slot value)
  "VALUE, given for SLOT, as a border: nil, or a ring, which a MAKE-RING plist
stands for."
  (let ((border (if (and value (alexandria:proper-list-p value))
                    (apply #'make-ring value)
                    value)))
    (if (or (null border) (ring-p border))
        border
        (bad-value slot value "nil, or a ring or make-ring plist"))))

(defun make-ring (&key (width 0) (focused 0) (unfocused 0) (reserved-p t))
  "A ring WIDTH pixels wide, coloured FOCUSED or UNFOCUSED (colour
designators) by the window's focus. RESERVED-P: it takes space from the
window. Signals an error on an invalid value."
  (unless (typep reserved-p 'boolean)
    (bad-value :reserved-p reserved-p "t or nil"))
  (%make-ring (checked-count :width width)
              (checked-colour :focused focused)
              (checked-colour :unfocused unfocused)
              reserved-p))

(defun make-style (&key (inner-gap 0) (padding '(0 0 0 0)) (rings '())
                     (bar-height 0) (title-bars nil)
                     tab-focused tab-active tab-inactive
                     bar-focused bar-active bar-inactive bar-minimised
                     (bar-border 0)
                     font-family (font-size 0) (selection-width 0)
                     (selection-colour 0) (split-width 0) (split-colour 0)
                     (pad-dim #x00000033)
                     (float-offset '(16 16))
                     (float-margin 32) (float-shadow '((3 6) "#00000014"))
                     inner-border outer-border container-border embed-border nested-gap
                     (strip-centre :never) strip-centre-fitting
                     title-badge layout-icons icon-size pinned classified)
  "A style; with no arguments, the zero style: no gap, padding, rings or
chrome, and the float values and the pad dim at their defaults. PADDING is (top right bottom
left); RINGS are `ring`s, innermost first, reserved before unreserved; each
TAB-* and BAR-* is nil or (fill text) colour designators, the TAB-* pairs for a
shared tab bar and the BAR-* pairs for a title or folded strip, independent of
each other, but for BAR-MINIMISED, which a minimised bar and a minimised tab take
alike, each its inactive pair when it is nil; BAR-BORDER is the one colour of the
border a bar draws inside its box, over its fill, and wants to read on every face,
so it is not a pair; TITLE-BARS gives every visible tiled window an ordinary
title. SELECTION-* are the selection outline's width in pixels and its colour, and SPLIT-*
those of the strip that marks a pending split.
PAD-DIM is the colour of the wash
under a shown pad's windows. FLOAT-OFFSET is the two integers a
new float's box is offset by; FLOAT-MARGIN is how much of a clamped float stays
inside the area; FLOAT-SHADOW is nil or (offsets colour) for the strips cast
below a float. INNER-BORDER is nil or the border drawn inside the box a
window and its bar share, under the bar's own,
which is as wide, or 1px when there is none; OUTER-BORDER is nil or the one
drawn just outside that box, inside the rings, and one that is not reserved is
hidden where it would cross another box. Each is a ring or a MAKE-RING plist.
CONTAINER-BORDER is how wide a line runs inside the edge of each nested
container, under its bars and in space its windows give up: a width, T for 1,
or nil or 0 for none. It is in INNER-BORDER's colours, focused when the
container holds the focus, so there is none without one. EMBED-BORDER is nil or a
border, given as INNER-BORDER is, that frames an embed in that line's place: the bands
of what it shows are drawn clear inside it, and its bar is of the same colour.
NESTED-GAP is the inner gap between the children of a nested container, or nil for INNER-GAP.
STRIP-CENTRE and STRIP-CENTRE-FITTING are a scrolling strip's :centre and
:centre-fitting where its root gives none (RUN-CENTRE, RUN-CENTRE-FITTING): :never,
:always or :on-overflow, and t or nil. TITLE-BADGE is nil or a string put before
the label of every bar and tab. LAYOUT-GLYPHS is a plist of a rule and the
string a bar shows at its right end for a container of that rule (BAR-GLYPH);
GLYPH-SIZE is the font size it is drawn at, or nil for FONT-SIZE.
PINNED is a plist of style changes laid over the style of the pinned context (PINNED-STYLE): any setting but PINNED, CLASSIFIED and those
a context has its own value for. CLASSIFIED is a list of entries
((name value) . changes), each a classification and the colours a matching
subject takes, the later entry winning; CHECKED-CLASSIFIED. Lists and strings are copied. Signals an error on an invalid
value."
  (%make-style (checked-count :inner-gap inner-gap)
               (checked-padding padding)
               (checked-rings rings)
               (checked-count :bar-height bar-height)
               (checked-boolean :title-bars title-bars)
               (checked-colour-pair :tab-focused tab-focused)
               (checked-colour-pair :tab-active tab-active)
               (checked-colour-pair :tab-inactive tab-inactive)
               (checked-colour-pair :bar-focused bar-focused)
               (checked-colour-pair :bar-active bar-active)
               (checked-colour-pair :bar-inactive bar-inactive)
               (checked-colour-pair :bar-minimised bar-minimised)
               (checked-colour :bar-border bar-border)
               (checked-font-family font-family)
               (checked-count :font-size font-size)
               (checked-count :selection-width selection-width)
               (checked-colour :selection-colour selection-colour)
               (checked-count :split-width split-width)
               (checked-colour :split-colour split-colour)
               (checked-colour :pad-dim pad-dim)
               (checked-float-offset float-offset)
               (checked-count :float-margin float-margin)
               (checked-float-shadow float-shadow)
               (checked-border :inner-border inner-border)
               (checked-border :outer-border outer-border)
               (checked-container-border container-border)
               (checked-border :embed-border embed-border)
               (and nested-gap (checked-count :nested-gap nested-gap))
               (if (member strip-centre '(:never :always :on-overflow))
                   strip-centre
                   (bad-value :strip-centre strip-centre ":never, :always or :on-overflow"))
               (checked-boolean :strip-centre-fitting strip-centre-fitting)
               (checked-title-badge title-badge)
               (checked-layout-icons layout-icons)
               (and icon-size (checked-count :icon-size icon-size))
               (checked-pinned pinned)
               (checked-classified classified)))

(defun style-with (style &rest changes)
  "A style like STYLE with the slots named in the keyword plist CHANGES
replaced. Checked as by `make-style`; an unknown keyword signals an error."
  (apply #'make-style
         (append changes
                 (list :inner-gap (style-inner-gap style)
                       :padding (style-padding style)
                       :rings (style-rings style)
                       :bar-height (style-bar-height style)
                       :title-bars (style-title-bars style)
                       :tab-focused (style-tab-focused style)
                       :tab-active (style-tab-active style)
                       :tab-inactive (style-tab-inactive style)
                       :bar-focused (style-bar-focused style)
                       :bar-active (style-bar-active style)
                       :bar-inactive (style-bar-inactive style)
                       :bar-minimised (style-bar-minimised style)
                       :bar-border (style-bar-border style)
                       :font-family (style-font-family style)
                       :font-size (style-font-size style)
                       :selection-width (style-selection-width style)
                       :selection-colour (style-selection-colour style)
                       :split-width (style-split-width style)
                       :split-colour (style-split-colour style)
                       :pad-dim (style-pad-dim style)
                       :float-offset (style-float-offset style)
                       :float-margin (style-float-margin style)
                       :float-shadow (style-float-shadow style)
                       :inner-border (style-inner-border style)
                       :outer-border (style-outer-border style)
                       :container-border (style-container-border style)
                       :embed-border (style-embed-border style)
                       :nested-gap (style-nested-gap style)
                       :strip-centre (style-strip-centre style)
                       :strip-centre-fitting (style-strip-centre-fitting style)
                       :title-badge (style-title-badge style)
                       :layout-icons (style-layout-icons style)
                       :icon-size (style-icon-size style)
                       :pinned (style-pinned style)
                       :classified (style-classified style)))))

(defun pinned-style (style)
  "STYLE with its pinned changes laid over it: what the pinned context's plans
read, less the context's own changes. STYLE itself when it has none."
  (let ((changes (style-pinned style)))
    (if changes (apply #'style-with style changes) style)))

;;; Classified changes: the colours that matching entries give a subject, merged
;;; leaf by leaf, then laid over a style, whose sizes they inherit.

(defun merged-plist (earlier later &optional (combine (lambda (key old new)
                                                       (declare (ignore key old))
                                                       new)))
  "A fresh plist of EARLIER with each value of LATER put under its key, as
COMBINE, a function of key, earlier value and later value, answers it."
  (let ((merged (copy-list earlier)))
    (loop for (key value) on later by #'cddr
          do (setf (getf merged key) (funcall combine key (getf merged key) value)))
    merged))

(defun merged-change (key old new)
  "The changes OLD and NEW of KEY as one, NEW winning leaf by leaf."
  (case key
    ((:inner-border :outer-border) (merged-plist old new))
    (:rings (loop for i below (max (length old) (length new))
                  collect (merged-plist (nth i old) (nth i new))))
    (t new)))

(defun merged-classified-changes (changes)
  "The CHANGES of the entries a subject matches, a list of plists in list
order, as one plist in the same grammar, without :rises."
  (reduce (lambda (merged entry)
            (merged-plist merged (alexandria:remove-from-plist entry :rises)
                          #'merged-change))
          changes :initial-value '()))

(defun pair-changes (changes)
  "The bar and tab pairs of CHANGES."
  (loop for (key change) on changes by #'cddr
        when (member key +pair-keys+) append (list key change)))

(defun recoloured (ring sides)
  "RING with the colours SIDES gives, its width and reserve kept; NIL for a
NIL RING."
  (and ring (%make-ring (ring-width ring)
                        (getf sides :focused (ring-focused ring))
                        (getf sides :unfocused (ring-unfocused ring))
                        (ring-reserved-p ring))))

(defun classified-setting (key change style)
  "The value STYLE-WITH takes for KEY to lay CHANGE over STYLE, or NIL where
STYLE has nothing for CHANGE to colour."
  (case key
    (:inner-border (recoloured (style-inner-border style) change))
    (:outer-border (recoloured (style-outer-border style) change))
    (:rings (let ((rings (style-rings style)))
              (and (loop for nil in rings for sides in change thereis sides)
                   (loop for ring in rings
                         for i from 0
                         collect (recoloured ring (nth i change))))))
    (:float-shadow (let ((shadow (style-float-shadow style)))
                     (and shadow (list (first shadow) change))))
    (t change)))

(defun classified-settings (changes style)
  "The plist STYLE-WITH takes to lay CHANGES, as MERGED-CLASSIFIED-CHANGES
answers them, over STYLE."
  (loop for (key change) on changes by #'cddr
        for value = (classified-setting key change style)
        when value append (list key value)))

;;; Derived values

(defun gap-shares (style)
  "The inner gap of STYLE split in two: (values floor ceiling)."
  (let ((gap (style-inner-gap style)))
    (values (floor gap 2) (ceiling gap 2))))

(defun outer-bands (style)
  "The rings STYLE draws outside an item's box, innermost first: its outer
border, if it has one, then its rings."
  (let ((outer (style-outer-border style)))
    (if outer (cons outer (style-rings style)) (style-rings style))))

(defun reserved-width (style)
  "The summed widths of STYLE's reserved outer bands."
  (loop for ring in (outer-bands style)
        when (ring-reserved-p ring) sum (ring-width ring)))

(defun rings-width (style)
  "The summed widths of every outer band STYLE draws, reserved or not: how far
it reaches out from the box it is drawn around."
  (loop for ring in (outer-bands style) sum (ring-width ring)))

(defun inner-border-width (style)
  "How far STYLE's inner border reaches in from the edge of an item's box."
  (let ((border (style-inner-border style)))
    (if border (ring-width border) 0)))

(defun shared-border (style)
  "How far neighbouring boxes overlap where STYLE's gap does not part them, so
that they share one border: the width of their outermost reserved border, or 0
when reserved rings part them."
  (let ((outer (style-outer-border style)))
    (cond ((find-if (lambda (ring) (and (ring-reserved-p ring)
                                        (plusp (ring-width ring))))
                    (style-rings style))
           0)
          ((and outer (ring-reserved-p outer) (plusp (ring-width outer)))
           (ring-width outer))
          (t (inner-border-width style)))))

(defun seam-overlap (style)
  "How far neighbouring boxes overlap under STYLE: its SHARED-BORDER when there
is no gap, else 0."
  (if (plusp (style-inner-gap style)) 0 (shared-border style)))

(defun overlap-allowance (style)
  "The most that boxes which only share a border may overlap anywhere under
STYLE: some do even where it has a gap, as in an accordion."
  (max (shared-border style) (inner-border-width style)))

(defun nested-style (style)
  "STYLE as it applies to the children of a nested container."
  (let ((gap (style-nested-gap style)))
    (if (member gap (list nil (style-inner-gap style)))
        style
        (style-with style :inner-gap gap))))

(defun gaps-shown-p (style)
  "True when STYLE parts any tiles: those of the root, or a nested container's."
  (or (plusp (style-inner-gap style))
      (plusp (or (style-nested-gap style) 0))))

(defun floating-style (style)
  "STYLE, or NIL, as it applies to floats: without gaps, whatever the tiles have."
  (if (or (null style)
          (and (zerop (style-inner-gap style)) (null (style-nested-gap style))))
      style
      (style-with style :inner-gap 0 :nested-gap nil)))

(defun toggled-gaps (changes style)
  "CHANGES, a context's over STYLE, with its gaps closed when any shows, else
with STYLE's own gaps."
  (let ((others (alexandria:remove-from-plist changes :inner-gap :nested-gap)))
    (if (gaps-shown-p (apply #'style-with style changes))
        (list* :inner-gap 0 :nested-gap nil others)
        others)))

(defun toggled-title-bars (changes style)
  "CHANGES, a context's over STYLE, with title bars set to the opposite of what
the two give now. It holds that value whatever STYLE becomes."
  (list* :title-bars (not (style-title-bars (apply #'style-with style changes)))
         (alexandria:remove-from-plist changes :title-bars)))

(defun shown-ring (ring)
  "RING, or NIL for one that is NIL or has no width."
  (and ring (plusp (ring-width ring)) ring))

(defun embed-frame (style)
  "The ring STYLE frames an embed with, or NIL for none."
  (shown-ring (style-embed-border style)))

(defun container-line (style)
  "The ring STYLE draws inside the edge of a nested container, or NIL: there is none
without an inner border, whose colours it takes."
  (let ((inner (style-inner-border style)))
    (and inner
         (shown-ring (%make-ring (style-container-border style)
                                 (ring-focused inner) (ring-unfocused inner) t)))))

(defun legible-on (fill)
  "Black or white, whichever reads better on the colour FILL."
  (flet ((channel (offset) (ldb (byte 8 offset) fill)))
    (if (< 128 (+ (* 0.299 (channel 24)) (* 0.587 (channel 16)) (* 0.114 (channel 8))))
        #x000000ff
        #xffffffff)))

(defun bar-line-width (style)
  "How wide a bar's border and tab dividers are under STYLE: as wide as its
inner border, so that the two line up; 1 when it has none."
  (max 1 (inner-border-width style)))

(defun bar-line-colour (style)
  "The colour of a bar's border and tab dividers under STYLE: its :bar-border,
else its inner border's unfocused colour, so it never follows the focus; 0 when
it has neither."
  (let ((border (style-inner-border style)))
    (cond ((plusp (ldb (byte 8 0) (style-bar-border style)))
           (style-bar-border style))
          (border (ring-unfocused border))
          (t 0))))
