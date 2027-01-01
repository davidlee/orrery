(in-package #:orrery/tests)

(def-suite* chrome-applier :in :unit)

;;; Helpers. The applier's request functions are replaced with recorders
;;; (REQUESTS-SENT), so no test needs a compositor. The shared-memory calls are
;;; recorded only by the tests of prepare-buffer's allocation; the ones that
;;; run apply-chrome use real shared memory and paint.

(defparameter *shm-calls*
  '((:memfd-create . memfd-create)
    (:ftruncate . %ftruncate)
    (:mmap . mmap)
    (:munmap . munmap)
    (:close . %close))
  "The shared-memory functions the applier's buffer code calls.")

(defparameter *applier-requests*
  '((:create-pool . com.andrewsoutar.cl-wayland-client:wl-shm-create-pool)
    (:create-buffer . com.andrewsoutar.cl-wayland-client:wl-shm-pool-create-buffer)
    (:create-surface . com.andrewsoutar.cl-wayland-client:wl-compositor-create-surface)
    (:create-region . com.andrewsoutar.cl-wayland-client:wl-compositor-create-region)
    (:add-region . com.andrewsoutar.cl-wayland-client:wl-region-add)
    (:get-decoration . rwm:river-window-v1-get-decoration-above)
    (:get-decoration-below . rwm:river-window-v1-get-decoration-below)
    (:get-shell-surface . rwm:river-window-manager-v1-get-shell-surface)
    (:get-node . rwm:river-shell-surface-v1-get-node)
    (:set-input-region . com.andrewsoutar.cl-wayland-client:wl-surface-set-input-region)
    (:destroy-region . com.andrewsoutar.cl-wayland-client:wl-region-destroy)
    (:destroy-buffer . com.andrewsoutar.cl-wayland-client:wl-buffer-destroy)
    (:destroy-pool . com.andrewsoutar.cl-wayland-client:wl-shm-pool-destroy)
    (:attach . com.andrewsoutar.cl-wayland-client:wl-surface-attach)
    (:damage . com.andrewsoutar.cl-wayland-client:wl-surface-damage)
    (:commit . com.andrewsoutar.cl-wayland-client:wl-surface-commit)
    (:manage-dirty . rwm:river-window-manager-v1-manage-dirty)
    (:decoration-sync . rwm:river-decoration-v1-sync-next-commit)
    (:shell-sync . rwm:river-shell-surface-v1-sync-next-commit)
    (:set-offset . rwm:river-decoration-v1-set-offset)
    (:set-position . rwm:river-node-v1-set-position)
    (:destroy-node . rwm:river-node-v1-destroy)
    (:destroy-decoration . rwm:river-decoration-v1-destroy)
    (:destroy-shell-surface . rwm:river-shell-surface-v1-destroy)
    (:destroy-surface . com.andrewsoutar.cl-wayland-client:wl-surface-destroy)
    (:get-viewport . orrery.wm::wp-viewporter-get-viewport)
    (:set-destination . orrery.wm::wp-viewport-set-destination)
    (:destroy-viewport . orrery.wm::wp-viewport-destroy)
    (:create-u32-rgba-buffer .
     orrery.wm::wp-single-pixel-buffer-manager-v1-create-u32-rgba-buffer))
  "The wl_* and river requests the applier sends, by the keyword a recording
names them with.")

(defparameter *applier-functions* (append *shm-calls* *applier-requests*)
  "Everything the applier calls: the requests and the shared-memory functions.")

(defun constant-results (alist)
  "ALIST of keyword and value as the RESULTS of REQUESTS-SENT: each call
returns its value."
  (loop for (keyword . value) in alist
        collect (cons keyword (constantly value))))

(defun sized-item (width height)
  "A chrome item of WIDTH by HEIGHT with an empty picture. The sizes pass
through ordinary arguments so a deliberately bad one is no compile-time error."
  (make-chrome-item :key (list :bar 0) :origin (list :screen 0 0)
                    :width width :height height :picture '()))

(defun a-buffer (&optional (name :buffer))
  "A buffer holding stand-in handles named after NAME."
  (make-buffer :proxy (list name :proxy) :pool (list name :pool) :fd 7
               :pointer (cffi:make-pointer 4096) :size 4096))

(defun buffer-cleared-p (buffer)
  "True when every handle slot of BUFFER is NIL."
  (not (or (buffer-proxy buffer) (buffer-pool buffer) (buffer-fd buffer)
           (buffer-pointer buffer))))

;;; prepare-buffer's limits

(defun escaped-error-text (calls)
  "The condition text of the error CALLS end with; nil when none escaped."
  (second (first (calls-named :error calls))))

(defun only-error-p (fragment calls)
  "True when CALLS are one escaped error and nothing else, its text containing
FRAGMENT."
  (and (= 1 (length calls))
       (let ((text (escaped-error-text calls)))
         (and text (search fragment text) t))))

(defun ends-in-error-p (fragment calls)
  "True when the last of CALLS is an escaped error whose text contains FRAGMENT."
  (let ((last (car (last calls))))
    (and (eq :error (first last)) (search fragment (second last)) t)))

(defparameter *refused-sizes*
  '((0 10) (10 0) (-1 10) (10 -1) (1.5 10) (10 1.5) (nil 10) (10 nil)
    (32768 10) (10 32768)
    (32767 32767))
  "Width and height prepare-buffer refuses: not positive integers, above
cairo's 32767 limit, and 32767 square, whose stride times height exceeds
2^31-1 while each side is within the limit.")

(test prepare-buffer-refuses-each-bad-size-before-allocating-or-sending
  (let ((wm (make-test-wm)))
    (loop for (width height) in *refused-sizes*
          do (is (only-error-p "cannot be drawn"
                               (requests-sent
                                *applier-functions*
                                (lambda () (prepare-buffer wm (sized-item width height)))))
                 "~Sx~S: expected the size refusal and no allocation or request"
                 width height))))

(test prepare-buffer-lets-the-largest-width-through-to-allocation
  (let* ((wm (make-test-wm))
         (calls (requests-sent
                 *applier-functions*
                 (lambda () (prepare-buffer wm (sized-item 32767 1)))
                 :results (constant-results '((:memfd-create . -1))))))
    (is (= 1 (length (calls-named :memfd-create calls)))
        "a 32767x1 item reaches memfd_create")
    (is (null (calls-named :create-pool calls))
        "the failed memfd_create ends the allocation")
    (is (ends-in-error-p "memfd_create" calls)
        "the failed memfd_create signals: ~S" (escaped-error-text calls))))

;;; emit-buffer

(defun emitted (role buffer width height)
  "The calls emit-buffer makes for a chrome-surface of surface :SURFACE and ROLE."
  (requests-sent
   *applier-functions*
   (lambda ()
     (emit-buffer (make-chrome-surface :surface :surface :role role)
                  buffer width height))))

(test emit-buffer-attaches-damages-syncs-and-commits-in-that-order
  (let* ((buffer (a-buffer))
         (role (make-instance 'rwm:river-decoration-v1)))
    (is (equal (list '(:attach :surface (:buffer :proxy) 0 0)
                     '(:damage :surface 0 0 30 12)
                     (list :decoration-sync role)
                     '(:commit :surface))
               (emitted role buffer 30 12)))))

(test emit-buffer-syncs-a-shell-surface-through-its-own-request
  (let ((role (make-instance 'rwm:river-shell-surface-v1)))
    (is (equal (list '(:attach :surface (:buffer :proxy) 0 0)
                     '(:damage :surface 0 0 30 12)
                     (list :shell-sync role)
                     '(:commit :surface))
               (emitted role (a-buffer) 30 12)))))

(test emit-buffer-without-a-buffer-sends-a-null-attach-and-no-damage
  (let ((role (make-instance 'rwm:river-decoration-v1)))
    (is (equal (list '(:attach :surface nil 0 0)
                     (list :decoration-sync role)
                     '(:commit :surface))
               (emitted role nil 30 12)))))

(test emit-buffer-refuses-a-bad-size-before-sending-anything
  (let ((role (make-instance 'rwm:river-decoration-v1)))
    (loop for (width height) in '((0 10) (10 0) (-1 10) (1.5 10) (nil 10))
          do (is (only-error-p "cannot emit" (emitted role (a-buffer) width height))
                 "~Sx~S: expected the size refusal and no request" width height))))

;;; release-buffer

(defun with-stand-in-globals (wm)
  "WM, whose compositor and shm are stand-ins, as its manager is: the request
recorders ignore them."
  (setf (wm-compositor wm) :compositor
        (wm-shm wm) :shm)
  wm)

(defun chrome-test-wm (&rest make-test-wm-keys)
  "A test WM, built as MAKE-TEST-WM builds it from MAKE-TEST-WM-KEYS, with
stand-in globals (WITH-STAND-IN-GLOBALS)."
  (with-stand-in-globals (apply #'make-test-wm make-test-wm-keys)))

(defun with-single-pixel-globals (wm &key (viewporter :viewporter)
                                       (single-pixel-buffers :single-pixel-buffers))
  "Set WM's viewporter and single-pixel buffer manager to stand-ins, or either
to NIL, unbound, by its keyword."
  (setf (orrery.wm::wm-viewporter wm) viewporter
        (orrery.wm::wm-single-pixel-buffers wm) single-pixel-buffers)
  wm)

(defun dim-test-wm (&rest make-test-wm-keys)
  "A CHROME-TEST-WM, built from MAKE-TEST-WM-KEYS, with stand-in viewporter and
single-pixel-buffer globals bound."
  (with-single-pixel-globals (apply #'chrome-test-wm make-test-wm-keys)))

(defun dim-item (&optional (colour #x00000033))
  "A 4x4 pad dim item, one fill of COLOUR."
  (pad-dim-item (rect 0 0 4 4) colour))

(defun filled-ring-item (&optional (colour #x11223344))
  "A ring strip item with one fill of COLOUR, as a ring keeps wl_shm."
  (let ((window (make-window :window-proxy :window-node)))
    (make-chrome-item :key (list :ring window :top) :origin (list :screen 0 0)
                      :width 4 :height 4
                      :picture (list (list :fill 0 0 4 4 colour)))))

(defun wm-with-chrome (&key (key (list :bar 0)) current retired unmapped
                         (role :role) node item (surface :surface))
  "A test WM whose live table holds a chrome-surface under KEY, of ROLE, NODE,
SURFACE and ITEM, with the buffers CURRENT and RETIRED; with UNMAPPED true the
chrome-surface is on the unmapped list instead. Two values: the WM and the
chrome-surface."
  (let ((wm (chrome-test-wm))
        (chrome (make-chrome-surface :surface surface :role role :node node :item item
                                     :buffer current :retired retired)))
    (if unmapped
        (push chrome (wm-unmapped wm))
        (setf (gethash key (wm-chrome wm)) chrome))
    (values wm chrome)))

(defun released (wm buffer)
  "The calls release-buffer makes for the proxy of BUFFER."
  (requests-sent *applier-functions*
                 (lambda () (release-buffer wm (buffer-proxy buffer)))))

(test releasing-a-current-buffer-marks-it-and-frees-nothing
  (let ((buffer (a-buffer)))
    (let ((wm (wm-with-chrome :current buffer)))
      (is (null (released wm buffer)))
      (is (buffer-released-p buffer))
      (is (not (buffer-cleared-p buffer))))))

(test releasing-a-retired-buffer-frees-it-and-drops-it-from-the-list
  (let ((retired (a-buffer :old))
        (other (a-buffer :other)))
    (multiple-value-bind (wm chrome)
        (wm-with-chrome :current (a-buffer :current) :retired (list other retired))
      (let ((calls (released wm retired)))
        (is (equal '(:destroy-buffer :destroy-pool :munmap :close)
                   (kinds calls)))
        (is (equal '((:destroy-buffer (:old :proxy)) (:destroy-pool (:old :pool)))
                   (loop for call in calls
                         when (member (first call) '(:destroy-buffer :destroy-pool))
                           collect call))
            "the buffer's own wl_buffer and pool are destroyed")
        (is (buffer-cleared-p retired))
        (is (equal (list other) (chrome-surface-retired chrome)))))))

(test releasing-a-retired-buffer-of-an-unmapped-surface-frees-it
  (let ((retired (a-buffer :old)))
    (multiple-value-bind (wm chrome)
        (wm-with-chrome :retired (list retired) :unmapped t)
      (is (= 1 (length (calls-named :destroy-buffer (released wm retired)))))
      (is (buffer-cleared-p retired))
      (is (null (chrome-surface-retired chrome))))))

(test releasing-an-unknown-proxy-is-ignored
  (let ((known (a-buffer :known))
        (stranger (a-buffer :stranger)))
    (multiple-value-bind (wm chrome)
        (wm-with-chrome :current known :retired (list (a-buffer :old)))
      (is (null (released wm stranger)))
      (is (not (buffer-released-p known)))
      (is (= 1 (length (chrome-surface-retired chrome)))))))

;;; prepare-buffer frees what it allocated when it fails (EX-2)

(defun prepare-failing (&key results signals)
  "The calls prepare-buffer makes for a 4x4 item, with RESULTS and SIGNALS as
REQUESTS-SENT takes them (RESULTS as constants)."
  (let ((wm (make-test-wm)))
    (requests-sent *applier-functions*
                   (lambda () (prepare-buffer wm (sized-item 4 4)))
                   :results (constant-results results) :signals signals)))

(defun map-failed-pointer ()
  "mmap's failure value, as the pointer it returns."
  (cffi:make-pointer orrery.foreign::+map-failed-address+))

(test prepare-buffer-closes-the-memfd-once-when-ftruncate-fails
  (let ((calls (prepare-failing :results '((:memfd-create . 7) (:ftruncate . -1)))))
    (is (equal '(:memfd-create :ftruncate :close :error) (kinds calls))
        "calls were ~S" (kinds calls))
    (is (equal '((:close 7)) (calls-named :close calls)))))

(test prepare-buffer-closes-the-memfd-and-does-not-unmap-when-mmap-fails
  (let ((calls (prepare-failing :results `((:memfd-create . 7) (:ftruncate . 0)
                                           (:mmap . ,(map-failed-pointer))))))
    (is (equal '(:memfd-create :ftruncate :mmap :close :error) (kinds calls))
        "calls were ~S" (kinds calls))
    (is (equal '((:close 7)) (calls-named :close calls)))
    (is (null (calls-named :munmap calls)))))

(test prepare-buffer-frees-pool-mapping-and-memfd-in-reverse-when-create-buffer-fails
  (let ((calls (prepare-failing :results `((:memfd-create . 7) (:ftruncate . 0)
                                           (:mmap . ,(cffi:make-pointer 4096))
                                           (:create-pool . (:the :pool)))
                                :signals '(:create-buffer))))
    (is (equal '(:memfd-create :ftruncate :mmap :create-pool :create-buffer
                 :destroy-pool :munmap :close :error)
               (kinds calls))
        "calls were ~S" (kinds calls))
    (is (equal '((:destroy-pool (:the :pool))) (calls-named :destroy-pool calls)))
    (is (null (calls-named :destroy-buffer calls)))))

;;; Buffer ownership (EX-5)

(defun frees-p (calls)
  "True when CALLS, as call keywords, are the four frees of one buffer."
  (equal '(:destroy-buffer :destroy-pool :munmap :close) (kinds calls)))

(defun drawn-over (old &key (key (list :bar 0)))
  "Draw a new item over a live chrome-surface whose current buffer is OLD, with
prepare-buffer returning a fresh buffer. Four values: the calls (the
prepare-buffer stand-in records nothing), the chrome-surface, the new buffer
and the item."
  (let ((new (a-buffer :new))
        (item (make-chrome-item :key key :origin (list :screen 0 0)
                                :width 4 :height 4 :picture '())))
    (multiple-value-bind (wm chrome)
        (wm-with-chrome :key key :current old
                        :role (make-instance 'rwm:river-shell-surface-v1)
                        :node :node)
      (let ((calls (requests-sent
                    *applier-functions*
                    (lambda ()
                      (call-with-definitions
                       (list (cons 'prepare-buffer (lambda (wm item)
                                                     (declare (ignore wm item))
                                                     new)))
                       (lambda () (apply-chrome wm (list (list :draw item)))))))))
        (is (eq chrome (gethash key (wm-chrome wm))))
        (values calls chrome new item)))))

(test drawing-over-a-released-buffer-frees-it-at-once
  (let ((old (a-buffer :old)))
    (setf (buffer-released-p old) t)
    (multiple-value-bind (calls chrome new item) (drawn-over old)
      (is (equal '(:set-position :attach :damage :shell-sync :commit
                   :destroy-buffer :destroy-pool :munmap :close)
                 (kinds calls)))
      (is (equal '((:destroy-buffer (:old :proxy)) (:destroy-pool (:old :pool)))
                 (loop for call in calls
                       when (member (first call) '(:destroy-buffer :destroy-pool))
                         collect call)))
      (is (buffer-cleared-p old))
      (is (null (chrome-surface-retired chrome)))
      (is (eq new (chrome-surface-buffer chrome)))
      (is (eq item (chrome-surface-item chrome))))))

(test drawing-over-an-unreleased-buffer-only-retires-it
  (let ((old (a-buffer :old)))
    (multiple-value-bind (calls chrome new item) (drawn-over old)
      (is (equal '(:set-position :attach :damage :shell-sync :commit)
                 (kinds calls)))
      (is (not (buffer-cleared-p old)))
      (is (equal (list old) (chrome-surface-retired chrome)))
      (is (eq new (chrome-surface-buffer chrome)))
      (is (eq item (chrome-surface-item chrome))))))

(test destroy-all-chrome-destroys-each-surface-then-frees-its-buffers
  (let* ((current (a-buffer :current))
         (retired (a-buffer :retired))
         (unmapped-buffer (a-buffer :unmapped))
         (decoration (make-instance 'rwm:river-decoration-v1))
         (shell (make-instance 'rwm:river-shell-surface-v1)))
    (multiple-value-bind (wm live)
        (wm-with-chrome :current current :retired (list retired) :role decoration)
      (let ((unmapped (make-chrome-surface :surface :unmapped-surface :role shell
                                           :node :node :buffer unmapped-buffer)))
        (push unmapped (wm-unmapped wm))
        (let ((calls (requests-sent *applier-functions* (lambda () (destroy-all-chrome wm)))))
          (is (equal '(:destroy-decoration :destroy-surface
                       :destroy-buffer :destroy-pool :munmap :close
                       :destroy-buffer :destroy-pool :munmap :close
                       :destroy-node :destroy-shell-surface :destroy-surface
                       :destroy-buffer :destroy-pool :munmap :close)
                     (kinds calls))
              "calls were ~S" calls)
          (is (equal (list decoration :surface (list :current :proxy) (list :retired :proxy)
                           :node shell :unmapped-surface (list :unmapped :proxy))
                     (loop for call in calls
                           unless (member (first call) '(:destroy-pool :munmap :close))
                             collect (second call)))
              "each object is destroyed on its own handle, in order")
          (is (every #'buffer-cleared-p (list current retired unmapped-buffer)))
          (is (zerop (hash-table-count (wm-chrome wm))))
          (is (null (wm-unmapped wm)))
          (is (null (chrome-surface-retired live))))))))

(test freeing-a-buffer-twice-frees-nothing-twice
  (let* ((buffer (a-buffer))
         (calls (requests-sent *applier-functions*
                               (lambda ()
                                 (orrery.wm::free-buffer buffer)
                                 (orrery.wm::free-buffer buffer)))))
    (is (frees-p calls) "calls were ~S" calls)))

(test destroying-a-surface-whose-buffer-was-freed-frees-nothing-more
  (let ((buffer (a-buffer)))
    (requests-sent *applier-functions* (lambda () (orrery.wm::free-buffer buffer)))
    (let ((wm (wm-with-chrome :current buffer
                              :role (make-instance 'rwm:river-decoration-v1))))
      (is (equal '(:destroy-decoration :destroy-surface)
                 (kinds (requests-sent *applier-functions* (lambda () (destroy-all-chrome wm)))))))))

;;; apply-chrome's failure rule (EX-1, EX-2). These tests run apply-chrome over
;;; real shared memory and paint; only the wl_* and river requests are recorded.
;;; A constructor's recording returns its new object (the call's second
;;; argument), so each test names the objects apply-chrome made and compares
;;; them by identity.

(defun new-object (parent new &rest more)
  "What a constructor's recording returns: the fresh proxy it was given."
  (declare (ignore parent more))
  new)

(defparameter *constructor-results*
  (loop for keyword in '(:create-pool :create-buffer :create-surface :create-region
                         :get-decoration :get-decoration-below :get-shell-surface :get-node
                         :get-viewport :create-u32-rgba-buffer)
        collect (cons keyword #'new-object))
  "REQUESTS-SENT results that make the applier's constructors return real
proxies.")

(defun refused-record (&rest arguments)
  "A stand-in for record-chrome that fails."
  (declare (ignore arguments))
  (error "orrery test: record-chrome was made to fail."))

(defun applied (wm operations &key signals failing-record)
  "The requests apply-chrome sends for OPERATIONS on WM, recorded, with the
shared memory real. SIGNALS as REQUESTS-SENT takes it; with FAILING-RECORD true
record-chrome fails, a failure after the commit."
  (requests-sent *applier-requests*
                 (lambda ()
                   (call-with-definitions
                    (when failing-record
                      (list (cons 'orrery.wm::record-chrome #'refused-record)))
                    (lambda () (apply-chrome wm operations))))
                 :results *constructor-results* :signals signals))

(defun bar-item (&key (n 0) (width 4) (height 4) press-regions)
  "A tab bar item with an empty picture, taking a press in PRESS-REGIONS."
  (make-chrome-item :key (list :bar n) :origin (list :screen 0 0)
                    :width width :height height :picture '()
                    :press-regions press-regions))

(defun selection-item (&key (edge :top))
  "A selection outline strip item on EDGE with an empty picture."
  (make-chrome-item :key (list :selection 0 edge) :origin (list :screen 10 20)
                    :width 4 :height 4 :picture '()))

(defun ring-item (window)
  "A ring strip item of WINDOW, placed on screen at (0 0), with an empty picture."
  (make-chrome-item :key (list :ring window :top) :origin (list :screen 0 0)
                    :width 4 :height 4 :picture '()))

(defun shadow-item (window &key (layer 0) (edge :right) (dx 0) (dy 0))
  "A shadow strip item of WINDOW, its origin below the window at (DX DY), with an
empty picture."
  (make-chrome-item :key (shadow-key window layer edge)
                    :origin (list :window-below window dx dy)
                    :width 4 :height 4 :picture '()))

(defun redrawn (item)
  "A new item at ITEM's key, origin, size and press, its picture empty."
  (make-chrome-item :key (chrome-item-key item) :origin (chrome-item-origin item)
                    :width (chrome-item-width item) :height (chrome-item-height item)
                    :picture '() :press-regions (chrome-item-press-regions item)))

(defun taking-presses (item &rest press-regions)
  "ITEM drawn taking a press in PRESS-REGIONS instead."
  (make-chrome-item :key (chrome-item-key item) :origin (chrome-item-origin item)
                    :width (chrome-item-width item) :height (chrome-item-height item)
                    :picture (chrome-item-picture item) :press-regions press-regions))

(defun a-real-buffer ()
  "A buffer prepare-buffer made over real shared memory; its wl objects are
stand-ins."
  (let ((buffer nil)
        (wm (chrome-test-wm)))
    (requests-sent *applier-requests*
                   (lambda () (setf buffer (prepare-buffer wm (bar-item))))
                   :results *constructor-results*)
    buffer))

(defun release-real-buffers (&rest buffers)
  "Free BUFFERS (NIL ones are skipped), real memory and descriptors included;
their wl objects are recorded and dropped. A freed buffer frees nothing more."
  (requests-sent *applier-requests*
                 (lambda () (mapc #'orrery.wm::free-buffer (remove nil buffers)))))

(test a-vertical-items-picture-reaches-its-buffer-turned
  ;; the left half of the picture lying down, 8 by 4, is the lower half on screen
  (let ((buffer nil)
        (wm (chrome-test-wm)))
    (unwind-protect
         (progn
           (requests-sent *applier-requests*
                          (lambda ()
                            (setf buffer
                                  (prepare-buffer
                                   wm (make-chrome-item
                                       :key (list :bar 0) :origin (list :screen 0 0)
                                       :width 4 :height 8 :orientation :vertical
                                       :picture '((:fill 0 0 4 4 #xff0000ff))))))
                          :results *constructor-results*)
           (is (equal '(0 0 #xffff0000 #xffff0000)
                      (loop for (x y) in '((0 0) (3 3) (0 4) (3 7))
                            collect (cffi:mem-aref (buffer-pointer buffer) :uint32
                                                   (+ x (* 4 y)))))))
      (release-real-buffers buffer))))

(defun live-chrome (kind &key press-regions)
  "A WM whose live table shows a 4x4 item of KIND, :screen or :below, taking a
press in PRESS-REGIONS, on a chrome-surface holding a real buffer. Four values: the
WM, the chrome-surface, its buffer and its item."
  (let* ((item (ecase kind
                 (:screen (bar-item :press-regions press-regions))
                 (:below (shadow-item (make-window :window-proxy :window-node)))))
         (buffer (a-real-buffer)))
    (multiple-value-bind (wm chrome)
        (wm-with-chrome :key (chrome-item-key item) :current buffer :item item
                        :surface (make-instance 'com.andrewsoutar.cl-wayland-client:wl-surface)
                        :role (make-instance (ecase kind
                                               (:screen 'rwm:river-shell-surface-v1)
                                               (:below 'rwm:river-decoration-v1)))
                        :node (when (eq kind :screen) (make-instance 'rwm:river-node-v1)))
      (values wm chrome buffer item))))

(defun release-chrome-buffers (wm)
  "Free every buffer the chrome-surfaces of WM hold, current and retired: real
memory and descriptors."
  (apply #'release-real-buffers
         (loop for chrome in (orrery.wm::chrome-surfaces wm)
               collect (held-buffer chrome)
               append (chrome-surface-retired chrome))))

(defun kind-sync (kind)
  "The recording keyword of the sync_next_commit request of a KIND surface."
  (ecase kind (:screen :shell-sync) (:below :decoration-sync)))

(defun kind-place (kind)
  "The recording keyword of the request that places a KIND surface."
  (ecase kind (:screen :set-position) (:below :set-offset)))

(defparameter *destroy-keywords*
  '(:destroy-node :destroy-decoration :destroy-shell-surface :destroy-surface
    :destroy-buffer :destroy-pool)
  "The recording keywords of the requests that release an object.")

(defun destroyed (calls)
  "The destroy requests among CALLS, in order."
  (remove-if-not (lambda (call) (member (first call) *destroy-keywords*)) calls))

(defun made (keyword calls)
  "The object the first KEYWORD constructor call of CALLS returned."
  (third (first (calls-named keyword calls))))

(defun made-fd (calls)
  "The descriptor the first create-pool call of CALLS was given."
  (fourth (first (calls-named :create-pool calls))))

(defun fd-open-p (fd)
  "True when the descriptor FD is open in this process."
  (/= -1 (cffi:foreign-funcall "fcntl" :int fd :int 1 :int)))

(defun null-emit-p (calls surface sync role)
  "True when CALLS hold an emit with no buffer on SURFACE: a null attach, SYNC
of ROLE, then the commit, in a row."
  (let ((tail (member (list :attach surface nil 0 0) calls :test #'equal)))
    (and (equal (list sync role) (second tail))
         (equal (list :commit surface) (third tail)))))

(defun before-p (earlier later calls)
  "True when the call EARLIER comes before the call LATER in CALLS."
  (let ((i (position earlier calls :test #'equal))
        (j (position later calls :test #'equal)))
    (and i j (< i j))))

(defun contained-p (calls)
  "True when CALLS hold one contained failure, no escaped error and no request
for a render: a failed item is absent until the next render, which something
else causes."
  (and (= 1 (length (calls-named :contained calls)))
       (null (calls-named :error calls))
       (null (calls-named :manage-dirty calls))))

(defun held-buffer (chrome)
  "CHROME's current buffer; NIL for no chrome-surface."
  (and chrome (chrome-surface-buffer chrome)))

;;; FiveAM's IS evaluates the arguments of a macro form such as AND before
;;; testing them, so a test that must tolerate a missing chrome-surface asks
;;; one of these.

(defun holds-buffer-p (chrome proxy)
  "True when CHROME's current buffer is the wl_buffer PROXY."
  (let ((buffer (held-buffer chrome)))
    (and buffer (eq proxy (buffer-proxy buffer)))))

(defun shows-p (chrome item)
  "True when CHROME shows ITEM."
  (and chrome (eq item (chrome-surface-item chrome))))

(defun on-surface-p (chrome surface)
  "True when CHROME is the chrome-surface of the wl_surface SURFACE."
  (and chrome (eq surface (chrome-surface-surface chrome))))

;;; Showing part of a chrome item: a cut one carries the box it shows, and the
;;; applier alone makes the buffer, the surface and the input region that box.

(defun striped-item (width height steps &key (orientation :horizontal) (at '(10 20))
                                             press-boxes)
  "A bar item of WIDTH by HEIGHT on screen at AT painted by STEPS, turned as
ORIENTATION says, taking a press in each of PRESS-BOXES."
  (make-chrome-item :key (list :bar 0) :origin (cons :screen at)
                    :width width :height height :orientation orientation
                    :picture steps
                    :press-regions (loop for box in press-boxes
                                         collect (a-region :box box))))

(defun cut-to (item x y width height)
  "ITEM as CUT-CHROME leaves it on a display at (X Y), WIDTH by HEIGHT."
  (first (cut-chrome (list item) (rect x y width height))))

(defun shown-pixels (item)
  "The pixel words of the buffer PREPARE-BUFFER makes for ITEM, a list for each row
of its shown box."
  (destructuring-bind (x y width height) (chrome-item-shown-box item)
    (declare (ignore x y))
    (let ((buffer nil)
          (wm (chrome-test-wm)))
      (unwind-protect
           (progn
             (requests-sent *applier-requests*
                            (lambda () (setf buffer (prepare-buffer wm item)))
                            :results *constructor-results*)
             (loop for row below height
                   collect (loop for column below width
                                 collect (cffi:mem-aref (buffer-pointer buffer) :uint32
                                                        (+ column (* width row))))))
        (release-real-buffers buffer)))))

(defconstant +red-word+ #xffff0000)
(defconstant +green-word+ #xff00ff00)

(test a-vertical-bar-cut-at-its-top-or-bottom-shows-the-pixels-left
  ;; 8 long lying down, red then green, is green over red standing; 4 rows of each
  (let ((bar (striped-item 4 8 '((:fill 0 0 4 4 #xff0000ff) (:fill 4 0 4 4 #x00ff00ff))
                           :orientation :vertical)))
    (is (equal (list +green-word+ +red-word+ +red-word+ +red-word+ +red-word+)
               (mapcar #'first (shown-pixels (cut-to bar 0 23 100 100))))
        "cut 3 rows from the top")
    (is (equal (list +green-word+ +green-word+ +green-word+ +green-word+ +red-word+)
               (mapcar #'first (shown-pixels (cut-to bar 0 0 100 25))))
        "cut 3 rows from the bottom")))

(test a-horizontal-bar-cut-at-its-left-or-right-shows-the-pixels-left
  (let ((bar (striped-item 8 2 '((:fill 0 0 4 2 #xff0000ff) (:fill 4 0 4 2 #x00ff00ff)))))
    (is (equal (list +red-word+ +green-word+ +green-word+ +green-word+ +green-word+)
               (first (shown-pixels (cut-to bar 13 0 100 100))))
        "cut 3 columns from the left")
    (is (equal (list +red-word+ +red-word+ +red-word+ +red-word+ +green-word+)
               (first (shown-pixels (cut-to bar 0 0 15 100))))
        "cut 3 columns from the right")))

(test a-cut-item-is-placed-and-made-at-the-size-of-its-shown-box
  (let ((item (cut-to (striped-item 30 8 '()) 20 23 100 100)))
    (let* ((wm (chrome-test-wm))
           (calls (applied wm (list (list :create item)))))
      (unwind-protect
           (let ((surface (made :create-surface calls)))
             (is (equal '(20 23) (cddr (first (calls-named :set-position calls))))
                 "the surface is at the origin moved by the shown box")
             (is (eql (* 4 20 5) (fifth (first (calls-named :create-pool calls)))))
             (is (equal (list surface (made :create-buffer calls) 0 0)
                        (rest (first (calls-named :attach calls)))))
             (is (equal (list surface 0 0 20 5)
                        (rest (first (calls-named :damage calls))))))
        (release-chrome-buffers wm)))))

(test a-cut-item-is-moved-and-drawn-with-its-shown-box
  (let* ((bar (striped-item 30 8 '() :at '(90 20)))
         (moved (striped-item 30 8 '() :at '(90 30)))
         (wm (chrome-test-wm)))
    (unwind-protect
         (progn
           (applied wm (list (list :create (cut-to bar 100 0 100 100))))
           (is (equal '(100 30)
                      (cddr (first (calls-named
                                    :set-position
                                    (applied wm (list (list :move (cut-to moved 100 0
                                                                          100 100)))))))))
           (let ((calls (applied wm (list (list :draw (cut-to moved 110 0 100 100))))))
             (is (equal '(110 30) (cddr (first (calls-named :set-position calls)))))
             (is (equal '(0 0 10 8)
                        (cddr (first (calls-named :damage calls)))))))
      (release-chrome-buffers wm))))

(defun added-boxes (calls)
  "The boxes CALLS add to an input region."
  (mapcar #'cddr (calls-named :add-region calls)))

(test the-input-region-moves-with-a-cut-that-moves
  ;; The item's press regions stay; only the box it shows changes.
  (let ((bar (striped-item 8 4 '() :at '(0 0) :press-boxes '((0 0 3 4) (3 0 5 4))))
        (wm (chrome-test-wm)))
    (unwind-protect
         (progn
           (is (equal '((0 0 1 4) (1 0 5 4))
                      (added-boxes (applied wm (list (list :create
                                                           (cut-to bar 2 0 100 100))))))
               "the input region of the shown box, in the surface's coordinates")
           (is (equal '((0 0 4 4))
                      (added-boxes (applied wm (list (list :draw
                                                           (cut-to bar 4 0 100 100))))))
               "set again, moved"))
      (release-chrome-buffers wm))))

(test the-input-region-is-set-again-when-shown-changes-and-the-press-boxes-do-not
  (let ((bar (striped-item 8 4 '() :at '(0 0) :press-boxes '((0 0 2 4))))
        (wm (chrome-test-wm)))
    (unwind-protect
         (progn
           (applied wm (list (list :create (cut-to bar 0 0 6 100))))
           (is (= 1 (length (calls-named
                             :set-input-region
                             (applied wm (list (list :draw (cut-to bar 0 0 5 100)))))))))
      (release-chrome-buffers wm))))

(test an-item-that-stays-inside-the-rect-is-not-drawn-again
  ;; and one across the edge whose shown box has not changed is not either
  (dolist (at '((20 20) (96 20)))
    (let ((item (striped-item 8 4 '() :at at))
          (wm (chrome-test-wm)))
      (unwind-protect
           (progn
             (applied wm (list (list :create (cut-to item 0 0 100 100))))
             (is (null (chrome-operations (orrery.wm::live-chrome-items wm)
                                          (list (cut-to item 0 0 100 100))))
                 "~S" at))
        (release-chrome-buffers wm)))))

(test a-cut-item-longer-than-a-buffer-can-be-is-drawn-and-unmapped
  (let* ((item (cut-to (striped-item 40000 4 '((:fill 0 0 40000 4 #xff0000ff))
                                     :at '(-20000 0))
                       0 0 100 100))
         (wm (chrome-test-wm)))
    (unwind-protect
         (progn
           (let ((calls (applied wm (list (list :create item)))))
             (is (quiet-p calls) "~S" calls)
             (is (equal '(0 0 100 4) (cddr (first (calls-named :damage calls))))))
           (let ((calls (applied wm (list (list :destroy (chrome-item-key item))))))
             (is (quiet-p calls) "~S" calls)
             (is (= 1 (length (calls-named :attach calls))))))
      (release-chrome-buffers wm))))

;;; Create, before the commit

(defun check-create-failing-before-the-commit (item role-keyword role-destroy &optional node)
  "Apply a create of ITEM whose attach fails: the role (ROLE-KEYWORD names the
constructor, ROLE-DESTROY the destroy) and NODE (a constructor keyword or nil)
and the wl_surface are destroyed at once, then the new wl_buffer and pool."
  (let* ((wm (chrome-test-wm))
         (calls (applied wm (list (list :create item)) :signals '(:attach))))
    (is (= 1 (length (calls-named :attach calls))) "the attach failed: ~S" calls)
    (is (equal (append (when node
                         (list (list :destroy-node (made node calls))))
                       (list (list role-destroy (made role-keyword calls))
                             (list :destroy-surface (made :create-surface calls))
                             (list :destroy-buffer (made :create-buffer calls))
                             (list :destroy-pool (made :create-pool calls))))
               (destroyed calls))
        "destroyed: ~S" (destroyed calls))
    (is (null (gethash (chrome-item-key item) (wm-chrome wm))))
    (is (null (wm-unmapped wm)))
    (is (not (fd-open-p (made-fd calls))) "the descriptor was closed")
    (is (contained-p calls) "calls were ~S" calls)
    (is (contained-names-p calls ":CREATE" (format nil "~S" (chrome-key-kind (chrome-item-key item))))
        "the report names the operation and key kind: ~S" (calls-named :contained calls))))

(test create-failing-before-the-commit-destroys-a-ring-strip-then-its-buffer
  (check-create-failing-before-the-commit (ring-item (make-window :window-proxy :window-node))
                                          :get-shell-surface :destroy-shell-surface
                                          :get-node))

(test create-failing-before-the-commit-destroys-a-tab-bar-then-its-buffer
  (check-create-failing-before-the-commit (bar-item) :get-shell-surface :destroy-shell-surface
                                          :get-node))

(test create-failing-before-the-commit-destroys-a-selection-strip-then-its-buffer
  (check-create-failing-before-the-commit (selection-item) :get-shell-surface
                                          :destroy-shell-surface :get-node))

(test a-selection-strip-gets-a-shell-surface-a-node-and-an-empty-input-region
  ;; a (:screen x y) origin makes a shell surface, whatever the key's kind
  (let* ((item (selection-item))
         (wm (chrome-test-wm))
         (calls (applied wm (list (list :create item))))
         (live (gethash (chrome-item-key item) (wm-chrome wm))))
    (unwind-protect
         (progn
           (is (= 1 (length (calls-named :get-shell-surface calls))) "calls were ~S" calls)
           (is (= 1 (length (calls-named :get-node calls))))
           (is (= 1 (length (calls-named :set-input-region calls))))
           (is (null (calls-named :get-decoration calls)))
           (is (shows-p live item)))
      (release-real-buffers (held-buffer live)))))

(test a-ring-strip-gets-a-shell-surface-a-node-and-an-empty-input-region
  ;; DEC-242: a ring is not a decoration of its window, whose z the window owns,
  ;; so a bar could cover it. It is a shell surface raised on its own.
  (let* ((item (ring-item (make-window :window-proxy :window-node)))
         (wm (chrome-test-wm))
         (calls (applied wm (list (list :create item))))
         (live (gethash (chrome-item-key item) (wm-chrome wm))))
    (unwind-protect
         (progn
           (is (= 1 (length (calls-named :get-shell-surface calls))) "calls were ~S" calls)
           (is (= 1 (length (calls-named :get-node calls))))
           (is (= 1 (length (calls-named :set-input-region calls))))
           (is (null (calls-named :add-region calls)) "the ring takes no press")
           (is (null (calls-named :get-decoration calls)) "a decoration above was made")
           (is (member (list :set-position (chrome-surface-node live) 0 0) calls
                       :test #'equal)
               "the node is placed at the strip's own rect: ~S" calls)
           (is (shows-p live item)))
      (release-real-buffers (held-buffer live)))))

;;; Input regions (SL-024, EX-1, EX-3). Only a surface that takes a press takes
;;; a region over its box: a press on any other would go nowhere, so the rest go
;;; on taking an empty one and passing pointer and touch through.

(test a-strip-that-takes-a-press-takes-a-region-over-its-whole-box
  (let* ((item (bar-item :width 30 :height 12
                         :press-regions (list (a-region :box '(0 0 30 12)))))
         (wm (chrome-test-wm))
         (calls (applied wm (list (list :create item))))
         (live (gethash (chrome-item-key item) (wm-chrome wm))))
    (unwind-protect
         (let ((region (made :create-region calls)))
           (is (member (list :add-region region 0 0 30 12) calls :test #'equal)
               "calls were ~S" calls)
           (is (member (list :set-input-region (chrome-surface-surface live) region) calls
                       :test #'equal)
               "calls were ~S" calls))
      (release-real-buffers (held-buffer live)))))

(test a-bar-with-several-press-regions-takes-an-input-region-of-their-boxes
  (let* ((item (bar-item :width 30 :height 12
                         :press-regions (list (a-region :box '(0 0 10 12))
                                              (a-region :box '(20 0 10 12)))))
         (wm (chrome-test-wm))
         (calls (applied wm (list (list :create item))))
         (live (gethash (chrome-item-key item) (wm-chrome wm))))
    (unwind-protect
         (let ((region (made :create-region calls)))
           (is (equal (list (list :add-region region 0 0 10 12)
                            (list :add-region region 20 0 10 12))
                      (calls-named :add-region calls))))
      (release-real-buffers (held-buffer live)))))

(test a-chrome-that-takes-no-press-takes-an-empty-region
  ;; a fresh region with no rect added is the empty one
  (let* ((item (bar-item))
         (wm (chrome-test-wm))
         (calls (applied wm (list (list :create item))))
         (live (gethash (chrome-item-key item) (wm-chrome wm))))
    (unwind-protect
         (let ((region (made :create-region calls)))
           (is (null (calls-named :add-region calls)) "calls were ~S" calls)
           (is (member (list :set-input-region (chrome-surface-surface live) region) calls
                       :test #'equal)
               "calls were ~S" calls))
      (release-real-buffers (held-buffer live)))))

(test a-draw-that-changes-the-press-sets-a-new-region-before-its-commit
  ;; the item keeps its key, place and picture and names another cell: the
  ;; surface must commit the new region with the new picture
  (multiple-value-bind (wm chrome old item) (live-chrome :screen)
    (declare (ignore old))
    (unwind-protect
         (let* ((desired (taking-presses (redrawn item) (a-region :cell :now)))
                (calls (applied wm (list (list :draw desired)))))
           (is (= 1 (length (calls-named :add-region calls))) "calls were ~S" calls)
           (is (< (first-index :set-input-region calls) (first-index :commit calls))
               "the region came after the commit: ~S" calls))
      (release-real-buffers (held-buffer chrome)))))

(test a-draw-that-changes-only-the-target-keeps-its-region-and-commits
  ;; the same box, the same picture, and the press now reaching another window:
  ;; the region serves the box and need not be sent again, but the surface's
  ;; content has changed, so it commits. Drop the press regions from the content
  ;; comparison and this draw sends nothing at all.
  (multiple-value-bind (wm chrome old item) (live-chrome :screen :press-regions (list (a-region)))
    (declare (ignore old))
    (unwind-protect
         (let* ((desired (taking-presses (redrawn item) (a-region :window 'other)))
                (calls (applied wm (list (list :draw desired)))))
           (is (null (calls-named :set-input-region calls)) "calls were ~S" calls)
           (is (= 1 (length (calls-named :commit calls))) "calls were ~S" calls))
      (release-real-buffers (held-buffer chrome)))))

(test a-draw-that-keeps-the-press-sets-no-region
  ;; a repaint of a strip still taking the same press leaves the region alone
  (multiple-value-bind (wm chrome old item) (live-chrome :screen :press-regions (list (a-region)))
    (declare (ignore old))
    (unwind-protect
         (let ((calls (applied wm (list (list :draw (redrawn item))))))
           (is (null (calls-named :add-region calls))) "calls were ~S" calls)
      (release-real-buffers (held-buffer chrome)))))

(test a-draw-that-resizes-a-strip-sets-a-region-over-the-new-box
  ;; a strip that folds, opens or follows a resize keeps its press and changes
  ;; size: the input region covers the old box until it is sent again
  (multiple-value-bind (wm chrome old item) (live-chrome :screen :press-regions (list (a-region)))
    (declare (ignore old))
    (unwind-protect
         (let* ((bigger (make-chrome-item
                         :key (chrome-item-key item) :origin (chrome-item-origin item)
                         :width 40 :height 16 :picture '()
                         :press-regions (list (a-region :box '(0 0 40 16)))))
                (calls (applied wm (list (list :draw bigger)))))
           (let ((region (made :create-region calls)))
             (is (member (list :add-region region 0 0 40 16) calls :test #'equal)
                 "calls were ~S" calls)
             (is (< (first-index :set-input-region calls) (first-index :commit calls))
                 "the region came after the commit: ~S" calls)))
      (release-real-buffers (held-buffer chrome)))))

(test a-draw-that-moves-a-strip-keeps-its-region
  ;; the region is surface-local: another origin changes it in no way
  (multiple-value-bind (wm chrome old item) (live-chrome :screen :press-regions (list (a-region)))
    (declare (ignore old))
    (unwind-protect
         (let* ((moved (make-chrome-item
                        :key (chrome-item-key item) :origin (list :screen 30 40)
                        :width (chrome-item-width item)
                        :height (chrome-item-height item) :picture '()
                        :press-regions (chrome-item-press-regions item)))
                (calls (applied wm (list (list :move moved)))))
           (is (null (calls-named :set-input-region calls))) "calls were ~S" calls)
      (release-real-buffers (held-buffer chrome)))))

;;; Draw, before the commit

(test draw-failing-before-the-commit-removes-the-live-item-then-frees-the-new-buffer
  (multiple-value-bind (wm chrome old item) (live-chrome :screen)
    (unwind-protect
         (let* ((surface (chrome-surface-surface chrome))
                (role (chrome-surface-role chrome))
                (calls (applied wm (list (list :draw (redrawn item))) :signals '((:attach 1))))
                (new-buffer (list :destroy-buffer (made :create-buffer calls))))
           (is (null-emit-p calls surface :shell-sync role) "calls were ~S" calls)
           (is (equal (list new-buffer (list :destroy-pool (made :create-pool calls)))
                      (destroyed calls))
               "only the new buffer is freed: ~S" (destroyed calls))
           (is (before-p (list :attach surface nil 0 0) new-buffer calls)
               "the new buffer is freed after the null attach")
           (is (null (gethash (chrome-item-key item) (wm-chrome wm))))
           (is (equal (list chrome) (wm-unmapped wm)))
           (is (eq old (chrome-surface-buffer chrome)) "the old buffer is still the surface's")
           (is (not (buffer-cleared-p old)))
           (is (not (fd-open-p (made-fd calls))) "the new descriptor was closed")
           (is (contained-p calls) "calls were ~S" calls)
           (is (contained-names-p calls ":DRAW" ":BAR")
               "the report names the operation and key kind: ~S" (calls-named :contained calls)))
      (release-real-buffers old))))

(test draw-whose-prepare-fails-removes-the-live-item-and-frees-only-its-own-pool
  (multiple-value-bind (wm chrome old item) (live-chrome :screen)
    (unwind-protect
         (let* ((surface (chrome-surface-surface chrome))
                (role (chrome-surface-role chrome))
                (calls (applied wm (list (list :draw (redrawn item)))
                                :signals '((:create-buffer 1)))))
           (is (null-emit-p calls surface :shell-sync role) "calls were ~S" calls)
           (is (equal (list (list :destroy-pool (made :create-pool calls))) (destroyed calls))
               "only the failed prepare's pool is destroyed: ~S" (destroyed calls))
           (is (null (gethash (chrome-item-key item) (wm-chrome wm))))
           (is (equal (list chrome) (wm-unmapped wm)))
           (is (eq old (chrome-surface-buffer chrome)) "the old buffer is still the surface's")
           (is (not (buffer-cleared-p old)))
           (is (not (fd-open-p (made-fd calls))) "the new descriptor was closed")
           (is (contained-p calls) "calls were ~S" calls))
      (release-real-buffers old))))

;;; After the commit

(test create-failing-after-the-commit-unmaps-the-surface-and-keeps-its-objects
  (let* ((item (bar-item))
         (wm (chrome-test-wm))
         (calls (applied wm (list (list :create item)) :failing-record t))
         (chrome (first (wm-unmapped wm)))
         (buffer (held-buffer chrome)))
    (unwind-protect
         (progn
           (is (null-emit-p calls (made :create-surface calls) :shell-sync
                            (made :get-shell-surface calls))
               "calls were ~S" calls)
           (is (null (gethash (chrome-item-key item) (wm-chrome wm))))
           (is (= 1 (length (wm-unmapped wm))))
           (is (on-surface-p chrome (made :create-surface calls)))
           (is (holds-buffer-p chrome (made :create-buffer calls))
               "the surface owns the new buffer")
           (is (null (destroyed calls)) "nothing is destroyed yet: ~S" (destroyed calls))
           (is (fd-open-p (made-fd calls)) "the new descriptor is still open")
           (is (contained-p calls) "calls were ~S" calls))
      (release-real-buffers buffer))))

(test draw-failing-after-the-commit-unmaps-the-surface-and-retires-the-old-buffer
  (multiple-value-bind (wm chrome old item) (live-chrome :below)
    (let* ((surface (chrome-surface-surface chrome))
           (role (chrome-surface-role chrome))
           (calls (applied wm (list (list :draw (redrawn item))) :failing-record t))
           (new (chrome-surface-buffer chrome)))
      (unwind-protect
           (progn
             (is (null-emit-p calls surface :decoration-sync role) "calls were ~S" calls)
             (is (null (gethash (chrome-item-key item) (wm-chrome wm))))
             (is (equal (list chrome) (wm-unmapped wm)))
             (is (holds-buffer-p chrome (made :create-buffer calls))
                 "the new buffer is current")
             (is (equal (list old) (chrome-surface-retired chrome)) "the old one is retired")
             (is (not (buffer-cleared-p old)) "river has not released it")
             (is (null (destroyed calls)) "nothing is destroyed yet: ~S" (destroyed calls))
             (is (contained-p calls) "calls were ~S" calls))
        (release-real-buffers old new)))))

;;; Move

(test move-failing-removes-the-live-item
  (dolist (kind '(:screen :below))
    (multiple-value-bind (wm chrome old item) (live-chrome kind)
      (unwind-protect
           (let* ((surface (chrome-surface-surface chrome))
                  (role (chrome-surface-role chrome))
                  (calls (applied wm (list (list :move (redrawn item)))
                                  :signals (list (kind-place kind)))))
             (is (= 1 (length (calls-named (kind-place kind) calls)))
                 "~S: the placement failed" kind)
             (is (null-emit-p calls surface (kind-sync kind) role)
                 "~S: calls were ~S" kind calls)
             (is (null (gethash (chrome-item-key item) (wm-chrome wm))) "~S" kind)
             (is (equal (list chrome) (wm-unmapped wm)) "~S" kind)
             (is (null (destroyed calls)) "~S: nothing is destroyed yet" kind)
             (is (eq old (chrome-surface-buffer chrome)) "~S" kind)
             (is (contained-p calls) "~S: calls were ~S" kind calls))
        (release-real-buffers old)))))

;;; A failing unmapping emit

(test destroy-whose-unmapping-emit-fails-destroys-the-surface-at-once
  (multiple-value-bind (wm chrome old item) (live-chrome :screen)
    (unwind-protect
         (let* ((surface (chrome-surface-surface chrome))
                (node (chrome-surface-node chrome))
                (role (chrome-surface-role chrome))
                (proxy (buffer-proxy old))
                (pool (buffer-pool old))
                (calls (applied wm (list (list :destroy (chrome-item-key item)))
                                :signals '(:attach))))
           (is (member (list :attach surface nil 0 0) calls :test #'equal)
               "the null attach was sent: ~S" calls)
           (is (equal (list (list :destroy-node node)
                            (list :destroy-shell-surface role)
                            (list :destroy-surface surface)
                            (list :destroy-buffer proxy)
                            (list :destroy-pool pool))
                      (destroyed calls))
               "destroyed: ~S" (destroyed calls))
           (is (null (gethash (chrome-item-key item) (wm-chrome wm))))
           (is (null (wm-unmapped wm)))
           (is (buffer-cleared-p old))
           (is (contained-p calls) "calls were ~S" calls))
      (release-real-buffers old))))

(test draw-whose-removal-emit-fails-too-destroys-the-surface-then-frees-the-new-buffer
  (multiple-value-bind (wm chrome old item) (live-chrome :screen)
    (unwind-protect
         (let* ((surface (chrome-surface-surface chrome))
                (node (chrome-surface-node chrome))
                (role (chrome-surface-role chrome))
                (proxy (buffer-proxy old))
                (pool (buffer-pool old))
                (calls (applied wm (list (list :draw (redrawn item)))
                                :signals '((:attach 1) (:attach 2))))
                (released (destroyed calls)))
           (is (= 2 (length (calls-named :attach calls))) "both attaches were sent")
           (is (equal (list (list :destroy-node node)
                            (list :destroy-shell-surface role)
                            (list :destroy-surface surface)
                            (list :destroy-buffer proxy)
                            (list :destroy-pool pool)
                            (list :destroy-buffer (made :create-buffer calls))
                            (list :destroy-pool (made :create-pool calls)))
                      released)
               "destroyed: ~S" released)
           (is (= (length released) (length (remove-duplicates released :test #'equal)))
               "nothing is released twice")
           (is (null (gethash (chrome-item-key item) (wm-chrome wm))))
           (is (null (wm-unmapped wm)))
           (is (buffer-cleared-p old))
           (is (not (fd-open-p (made-fd calls))) "the new descriptor was closed")
           (is (contained-p calls) "calls were ~S" calls))
      (release-real-buffers old))))

(test create-after-the-commit-whose-unmapping-emit-fails-destroys-the-surface-at-once
  (let* ((item (bar-item))
         (wm (chrome-test-wm))
         (calls (applied wm (list (list :create item))
                         :failing-record t :signals '((:attach 2))))
         (released (destroyed calls)))
    (is (= 2 (length (calls-named :attach calls))) "both attaches were sent")
    (is (equal (list (list :destroy-node (made :get-node calls))
                     (list :destroy-shell-surface (made :get-shell-surface calls))
                     (list :destroy-surface (made :create-surface calls))
                     (list :destroy-buffer (made :create-buffer calls))
                     (list :destroy-pool (made :create-pool calls)))
               released)
        "destroyed: ~S" released)
    (is (= (length released) (length (remove-duplicates released :test #'equal)))
        "nothing is released twice")
    (is (null (gethash (chrome-item-key item) (wm-chrome wm))))
    (is (null (wm-unmapped wm)))
    (is (not (fd-open-p (made-fd calls))) "the new descriptor was closed")
    (is (contained-p calls) "calls were ~S" calls)))

;;; A release that fails inside replace-buffer

(test draw-whose-freeing-of-the-released-old-buffer-fails-leaves-the-rest-to-the-next-render
  (multiple-value-bind (wm chrome old item) (live-chrome :screen)
    (setf (buffer-released-p old) t)
    (let* ((old-proxy (buffer-proxy old))
           (old-pool (buffer-pool old))
           (node (chrome-surface-node chrome))
           (role (chrome-surface-role chrome))
           (surface (chrome-surface-surface chrome))
           (calls (applied wm (list (list :draw (redrawn item)))
                           :signals '((:destroy-buffer 1))))
           (new (chrome-surface-buffer chrome)))
      (unwind-protect
           (progn
             (is (equal (list (list :destroy-buffer old-proxy)) (destroyed calls))
                 "the old wl_buffer's destroy was attempted once: ~S" (destroyed calls))
             (is (null (gethash (chrome-item-key item) (wm-chrome wm))))
             (is (equal (list chrome) (wm-unmapped wm)))
             (is (holds-buffer-p chrome (made :create-buffer calls)) "the new buffer is current")
             (is (equal (list old) (chrome-surface-retired chrome)))
             (is (contained-p calls) "calls were ~S" calls)
             (let ((later (requests-sent *applier-requests*
                                         (lambda () (orrery.wm::destroy-unmapped-chrome wm)))))
               (is (equal (list (list :destroy-node node)
                                (list :destroy-shell-surface role)
                                (list :destroy-surface surface)
                                (list :destroy-buffer (made :create-buffer calls))
                                (list :destroy-pool (made :create-pool calls))
                                (list :destroy-pool old-pool))
                          (destroyed later))
                   "destroyed: ~S" (destroyed later))
               (is (buffer-cleared-p old) "the old buffer's free was finished")
               (is (null (chrome-surface-retired chrome)))
               (is (null (wm-unmapped wm)))))
        (release-real-buffers old new)))))

;;; A free that fails part way

(test a-free-that-fails-part-way-is-finished-by-the-next-one
  (let* ((buffer (a-real-buffer))
         (proxy (buffer-proxy buffer))
         (pool (buffer-pool buffer))
         (fd (buffer-fd buffer)))
    (unwind-protect
         (let ((first-try (requests-sent *applier-requests*
                                         (lambda () (orrery.wm::free-buffer buffer))
                                         :signals '((:destroy-pool 1)))))
           (is (ends-in-error-p "DESTROY-POOL" first-try) "the pool's destroy failed")
           (is (and (null (buffer-proxy buffer)) (null (buffer-pool buffer)))
               "each handle is cleared as it is released")
           (is (and (buffer-pointer buffer) (buffer-fd buffer) (fd-open-p fd))
               "the memory and descriptor are not yet released")
           (let ((second-try (requests-sent *applier-requests*
                                            (lambda () (orrery.wm::free-buffer buffer)))))
             (is (null (calls-named :error second-try)))
             (is (equal (list (list :destroy-buffer proxy) (list :destroy-pool pool))
                        (destroyed (append first-try second-try)))
                 "each wl object is destroyed once across both frees")
             (is (buffer-cleared-p buffer))
             (is (not (fd-open-p fd)))))
      (release-real-buffers buffer))))

;;; A chrome surface that fails to destroy keeps what it has not released and
;;; stays listed; the others are still destroyed (SL-051 PHASE-02, DEC-448).

(defun listed-surface (name &key (role (make-instance 'rwm:river-decoration-v1)) item)
  "A chrome-surface of wl_surface NAME holding ROLE and a stand-in buffer named
after NAME, for the destroy loop's tests."
  (make-chrome-surface :surface name :role role :buffer (a-buffer name) :item item))

(defun destroyed-handles (calls)
  "The handle each destroy request of CALLS names, in order."
  (mapcar #'second (destroyed calls)))

(defun destroy-pass (wm &key signals (destroy #'orrery.wm::destroy-unmapped-chrome))
  "The calls one DESTROY of WM makes with the applier's requests recorded,
SIGNALS as REQUESTS-SENT takes them."
  (requests-sent *applier-functions* (lambda () (funcall destroy wm)) :signals signals))

(test a-surface-whose-destroy-fails-stays-listed-and-the-others-are-destroyed
  (let* ((wm (chrome-test-wm))
         (surfaces (mapcar #'listed-surface '(:a :b :c)))
         (failing (second surfaces))
         (role (chrome-surface-role failing)))
    (setf (wm-unmapped wm) (copy-list surfaces))
    (let ((first-pass (destroy-pass wm :signals '((:destroy-decoration 2)))))
      (is (equal (list failing) (wm-unmapped wm)) "only the failing surface stays")
      (is (= 1 (length (contained-in first-pass))) "calls were ~S" first-pass)
      (is (equal (list (chrome-surface-buffer (first surfaces))
                       (chrome-surface-buffer (third surfaces)))
                 (list nil nil))
          "the others' buffers were freed")
      (is (equal (list :b (list :b :proxy)) (list (chrome-surface-surface failing)
                                                 (buffer-proxy (chrome-surface-buffer failing))))
          "the failing surface keeps its wl_surface and buffer")
      (let ((second-pass (destroy-pass wm)))
        (is (null (wm-unmapped wm)) "a later render finishes it")
        (is (quiet-p second-pass))
        (let ((handles (destroyed-handles (append first-pass second-pass))))
          (is (= (length handles) (length (remove-duplicates handles :test #'equal)))
              "a handle was released twice: ~S" handles)
          (is (member role handles) "the failed role's destroy was attempted"))))))

(test a-free-failing-after-the-wl-buffer-keeps-the-buffer-for-the-next-pass
  (let* ((wm (chrome-test-wm))
         (chrome (listed-surface :a))
         (buffer (chrome-surface-buffer chrome)))
    (push chrome (wm-unmapped wm))
    (let ((first-pass (destroy-pass wm :signals '((:destroy-pool 1)))))
      (is (equal (list chrome) (wm-unmapped wm)))
      (is (eq buffer (chrome-surface-buffer chrome)) "the buffer stays in its slot")
      (is (and (null (buffer-proxy buffer)) (null (buffer-pool buffer))
               (buffer-pointer buffer) (buffer-fd buffer))
          "the wl_buffer and the pool were attempted, the mapping and fd are left")
      (is (equal '(:destroy-pool) (kinds (calls-named :destroy-pool first-pass))))
      (let ((second-pass (destroy-pass wm)))
        (is (null (wm-unmapped wm)))
        (is (buffer-cleared-p buffer))
        (is (equal '(:munmap :close) (kinds second-pass))
            "only the mapping and the fd remained: ~S" second-pass)
        (is (null (chrome-surface-buffer chrome)))))))

(test a-closed-windows-failing-strip-moves-to-unmapped-and-is-not-live-or-raiseable
  (let* ((window (make-window :window-proxy :window-node))
         (key (list :ring window :top))
         (item (ring-item window)))
    (multiple-value-bind (wm chrome)
        (wm-with-chrome :key key :item item :current (a-buffer)
                        :role (make-instance 'rwm:river-shell-surface-v1) :node :node)
      (let ((calls (destroy-pass wm :signals '(:destroy-shell-surface)
                                    :destroy (lambda (wm)
                                               (orrery.wm::destroy-window-chrome wm window)))))
        (is (= 1 (length (contained-in calls))) "calls were ~S" calls)
        (is (zerop (hash-table-count (wm-chrome wm))) "the strip is still live")
        (is (equal (list chrome) (wm-unmapped wm)) "the strip is in neither place")
        (is (null (requests-sent *render-requests*
                                 (lambda () (orrery.wm::raise-chrome wm key))))
            "a strip that failed to destroy was raised")))))

(test teardown-keeps-a-surface-whose-destroy-fails-listed
  (multiple-value-bind (wm live) (wm-with-chrome :current (a-buffer :live)
                                                 :role (make-instance 'rwm:river-decoration-v1))
    (declare (ignore live))
    (let ((unmapped (listed-surface :b)))
      (push unmapped (wm-unmapped wm))
      (let ((calls (destroy-pass wm :signals '((:destroy-decoration 2))
                                    :destroy #'orrery.wm::destroy-all-chrome)))
        (is (= 1 (length (contained-in calls))) "calls were ~S" calls)
        (is (equal (list unmapped) (wm-unmapped wm)))
        (is (zerop (hash-table-count (wm-chrome wm))))))))

(test a-failing-raise-does-not-stop-the-next-one-the-top-raise-included
  (let ((wm (chrome-test-wm))
        (window (make-window :window-proxy :window-node)))
    (setf (gethash '(:bar 1) (wm-chrome wm)) (make-chrome-surface :node :bar-1)
          (gethash '(:bar 2) (wm-chrome wm)) (make-chrome-surface :node :bar-2))
    (let ((calls (requests-sent
                  *render-requests*
                  (lambda ()
                    (orrery.wm::send-raise-operations
                     wm (list '(:raise-chrome (:bar 1)) (list :top window)
                              '(:raise-chrome (:bar 2)))))
                  :signals '((:place-top 1) (:place-top 2)))))
      (is (equal '(:bar-1 :window-node :bar-2) (placed-on-top calls))
          "every raise was attempted: ~S" calls)
      (is (= 2 (length (contained-in calls))) "calls were ~S" calls)
      (is (null (calls-named :error calls))))))

;;; Other operations proceed

(test a-failing-operation-does-not-stop-the-next-one
  (let* ((first-item (bar-item :n 0))
         (second-item (bar-item :n 1))
         (wm (chrome-test-wm))
         (calls (applied wm (list (list :create first-item) (list :create second-item))
                         :signals '((:attach 1))))
         (live (gethash (chrome-item-key second-item) (wm-chrome wm))))
    (unwind-protect
         (progn
           (is (null (gethash (chrome-item-key first-item) (wm-chrome wm))))
           (is (shows-p live second-item) "the second item is live")
           (is (= 1 (length (calls-named :commit calls))) "the second item was committed")
           (is (contained-p calls) "calls were ~S" calls))
      (release-real-buffers (held-buffer live)))))

(test raise-follows-the-desired-chrome-order
  ;; Unfocused tiled rings sit below the bars, and the focused ring sits
  ;; above them. Bars keep plan order. The missing bar's node is skipped. The
  ;; plan holds b, hidden, so the one cell's tiles tier takes b as its focus
  ;; and raises no window of its own.
  (let* ((wm (chrome-test-wm))
         (desired (list (ring-item 'a) (ring-item 'b) (bar-item :n "m") (bar-item :n "lost")
                        (bar-item :n "b") (selection-item :edge :top)
                        (selection-item :edge :left)))
         (operations (one-cell-raise (tiled-plan '((b 0 0 10 10 :hidden)))
                                     desired 'b)))
    (loop for (key node) in '(((:ring a :top) :unfocused-ring) ((:ring b :top) :focused-ring)
                              ((:bar "m") :bar-m)
                              ((:bar "b") :bar-b) ((:selection 0 :top) :strip-top)
                              ((:selection 0 :left) :strip-left))
          do (setf (gethash key (wm-chrome wm)) (make-chrome-surface :node node)))
    (is (equal '((:place-top :unfocused-ring) (:place-top :bar-m)
                 (:place-top :bar-b) (:place-top :focused-ring)
                 (:place-top :strip-top) (:place-top :strip-left))
               (requests-sent *render-requests*
                              (lambda ()
                                (dolist (operation operations)
                                  (orrery.wm::send-raise-operation wm operation))))))))

(test raise-chrome-places-the-live-surface-of-one-key-on-top-and-skips-a-key-with-none
  (let ((wm (chrome-test-wm)))
    (setf (gethash '(:bar 1) (wm-chrome wm)) (make-chrome-surface :node :bar-1))
    (is (equal '((:place-top :bar-1))
               (requests-sent *render-requests*
                              (lambda () (orrery.wm::raise-chrome wm '(:bar 1))))))
    (is (null (requests-sent *render-requests*
                             (lambda () (orrery.wm::raise-chrome wm '(:bar 2))))))))

;;; The raise list in a WM (SL-016 PHASE-07, design § Stacking and render): the
;;; floats are raised after the bars, least recently focused first, so a float
;;; stays above the tiles. The tests read the :place-top requests, as nodes.

(defun placed-on-top (requests)
  "The node of each :place-top of REQUESTS, in order."
  (mapcar #'second (calls-named :place-top requests)))

(defun window-nodes-on-top (wm)
  "The nodes RENDER places on top in WM after replanning its cell, in order, for
a WM whose chrome is none. Run under a style of the test's own."
  (arranged wm)
  (placed-on-top (rendered wm)))

(test of-two-overlapping-floats-focusing-the-lower-one-raises-it-last-in-the-next-render
  (let ((*style* (bare-float-style))
        (wm (layered-wm '(:a :f :g) :floats '(:f :g))))
    (is (equal '(:f-node :g-node) (window-nodes-on-top wm))
        "fixture: g, focused last, lies above f")
    (run-command wm #'click-focus (first (wm-seats wm)) (window-in wm :f))
    (is (equal '(:g-node :f-node) (window-nodes-on-top wm))
        "the lower float is raised last")))

(test focus-last-between-a-float-and-a-tile-leaves-the-float-above-the-tile
  (let ((*style* (bare-float-style))
        (wm (layered-wm '(:b :a :f) :floats '(:f))))
    (is (equal '(:f-node) (window-nodes-on-top wm))
        "fixture: a float focused raises no tile")
    (run-command wm #'focus-last)
    (is (eq :a (focused-name wm)) "fixture: the tile has the focus")
    (is (equal '(:a-node :f-node) (window-nodes-on-top wm))
        "the float is raised after the focused tile")))

(test the-focused-tile-is-raised-before-the-bars-and-the-floats-after-them
  (let* ((*style* (barred-style))
         (by-name (windows-by-name 'a 'b 'c 'f 'g))
         (box '(1/4 1/4 1/2 1/2))
         (wm (make-test-wm :tree (sublis by-name '(tabbed () a b c))
                           :floating (sublis by-name `((f ,box) (g ,box)))
                           :focus (sublis by-name '(f g c))
                           :area '(0 0 800 600))))
    (apply #'register-windows wm (mapcar #'cdr by-name))
    (arranged wm)
    (let* ((desired (desired-chrome-of wm))
           (bars (loop for item in desired
                       when (eq :bar (chrome-key-kind (chrome-item-key item)))
                         collect (chrome-item-key item))))
      (is (= 1 (length bars)) "fixture: the tabbed container has a bar")
      (dolist (key bars)
        (setf (gethash key (wm-chrome wm)) (make-chrome-surface :node (list :surface key))))
      (is (equal (list* :c-node (list :surface (first bars)) '(:f-node :g-node))
                 (placed-on-top
                  (requests-sent
                   *render-requests*
                   (lambda ()
                     (dolist (operation (one-cell-raise (on-screen-plan wm) desired
                                                          (primary-focus wm)))
                       (orrery.wm::send-raise-operation wm operation))))))
          "the tile, the bar, then the floats"))))

;;; Across a context switch (SL-010 PHASE-03, design § Visibility → Chrome): the
;;; desired chrome comes from the incoming cell and is reconciled against what
;;; the outgoing cell left live, by key. No chrome code changes.

(defun live-chrome-keys-of (wm kind)
  "The keys of WM's live chrome-surfaces of KIND, :ring, :shadow, :bar or
:selection."
  (loop for key being the hash-keys of (wm-chrome wm)
        when (eq kind (chrome-key-kind key))
          collect key))

(defun ring-surfaces (wm window)
  "The live chrome-surface of each of WINDOW's four ring strips, NIL for a strip
that is not live."
  (loop for edge in '(:top :bottom :left :right)
        collect (gethash (list :ring window edge) (wm-chrome wm))))

(defun apply-desired-chrome (wm)
  "Apply the operations that turn WM's live chrome into what its current cell
asks for, as render does; return the calls recorded."
  (applied wm (chrome-operations (orrery.wm::live-chrome-items wm)
                                 (desired-chrome-of wm))))

(test a-context-switch-keeps-the-shared-windows-chrome-and-swaps-the-rest
  (let* ((a (make-window :a-window :a-node))
         (b (make-window :b-window :b-node))
         (c (make-window :c-window :c-node))
         (wm (chrome-test-wm
              :tree (list 'share-h nil a (list 'tabbed nil b))
              :focus (list b)
              :contexts (list (list :tree (list 'share-h nil a (list 'tabbed nil c))))))
         (style (barred-style :selection-width 2 :selection-colour #x83a598ff))
         (outgoing-cell (first (wm-cells wm)))
         (incoming-cell (second (wm-cells wm))))
    (replan outgoing-cell (cell-inputs outgoing-cell (rect 0 0 1000 600)
                                       :history (list b) :style style :stacking (list b)))
    (replan incoming-cell (cell-inputs incoming-cell (rect 0 0 1000 600)
                                       :history (list c) :style style :stacking (list c)))
    (unwind-protect
         (progn
           (with-saved-style
             ;; the selection replans the cell from *style*: the test's own
             (setf *style* style)
             (run-command-as wm (first (wm-seats wm)) #'select-parent))
           (apply-desired-chrome wm)
           (let ((a-before (ring-surfaces wm a))
                 (bars-before (live-chrome-keys-of wm :bar)))
             (is (every #'identity a-before) "a has no ring before the switch")
             (is (every #'identity (ring-surfaces wm b)) "b has no ring before the switch")
             (is (= 1 (length bars-before)))
             (is (live-chrome-keys-of wm :selection) "no selection outline before the switch")
             (switch-to-context wm (find-context wm 2))
             (let ((calls (apply-desired-chrome wm)))
               (is (every #'eq a-before (ring-surfaces wm a))
                   "a's ring strips were not the same live surfaces")
               (is (notany #'identity (ring-surfaces wm b)) "b's rings outlived the switch")
               (is (every #'identity (ring-surfaces wm c)) "c has no ring after the switch")
               (let ((bars-after (live-chrome-keys-of wm :bar)))
                 (is (= 1 (length bars-after)))
                 (is (null (intersection bars-before bars-after :test #'equal))
                     "the outgoing tab bar was kept"))
               (is (null (live-chrome-keys-of wm :selection)) "the selection outline survived")
               (is (null (destroyed calls)) "the switch destroyed before render's end")
               (is (destroyed (requests-sent
                               *applier-requests*
                               (lambda () (orrery.wm::destroy-unmapped-chrome wm))))
                   "the unmapped chrome was not destroyed at render's end"))))
      (release-chrome-buffers wm))))

;;; The shadow's below decorations (SL-016 PHASE-08, design § The shadow): a
;;; (:window-below window dx dy) item is a decoration below its window with an
;;; empty input region, so a click on it reaches what lies beneath.

(defun first-index (keyword calls)
  "The position of the first call of CALLS recorded under KEYWORD."
  (position keyword calls :key #'first))

(test a-below-decoration-is-made-below-the-window-with-an-empty-input-region-before-its-commit
  (let* ((window (make-window :proxy :node))
         (item (shadow-item window :dx 3 :dy 4))
         (wm (chrome-test-wm))
         (calls (applied wm (list (list :create item))))
         (live (gethash (chrome-item-key item) (wm-chrome wm))))
    (unwind-protect
         (let ((role (made :get-decoration-below calls)))
           (is (equal (list (list :get-decoration-below :proxy role
                                  (chrome-surface-surface live)))
                      (calls-named :get-decoration-below calls)))
           (is (null (calls-named :get-decoration calls)) "a decoration above was made")
           (is (member (list :set-offset role 3 4) calls :test #'equal)
               "calls were ~S" calls)
           (dolist (keyword '(:create-region :set-input-region :destroy-region))
             (is (= 1 (length (calls-named keyword calls))) "~S in ~S" keyword calls)
             (is (< (first-index keyword calls) (first-index :commit calls))
                 "~S came after the commit: ~S" keyword calls)))
      (release-chrome-buffers wm))))

(defun shadow-float-wm (style)
  "A floatable WM of the tiles a and b, a focused, built under STYLE, with
stand-in globals. The test runs the commands and the arrange under STYLE too."
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let ((*style* style))
      (values (with-stand-in-globals (floatable-wm (list a b) :focus (list a))) a))))

(defun toggle-and-apply-chrome (wm style)
  "Toggle the focused window of WM between tile and float under STYLE, arrange,
and apply the desired chrome; the calls recorded."
  (let ((*style* style))
    (run-command wm #'toggle-floating)
    (arranged wm)
    (apply-desired-chrome wm)))

(test floating-a-window-makes-its-shadow-below-it-and-tiling-it-unmakes-them
  (let ((style (test-style :float-shadow (list '(6) #x000000ff))))
    (multiple-value-bind (wm a) (shadow-float-wm style)
      (unwind-protect
          (let ((calls (toggle-and-apply-chrome wm style)))
            (is (null (set-exclusive-or
                       (list (shadow-key a 0 :right) (shadow-key a 0 :bottom))
                       (live-chrome-keys-of wm :shadow) :test #'equal))
                "the float's shadow keys; calls were ~S" calls)
            (is (equal '(:a :a) (mapcar #'second (calls-named :get-decoration-below calls))))
            (is (null (calls-named :get-decoration calls)) "a decoration above was made")
            (toggle-and-apply-chrome wm style)
            (is (null (live-chrome-keys-of wm :shadow)) "the shadow outlived its float"))
        (release-chrome-buffers wm)))))

;;; A folded strip's ring (DEC-242, EX-4): a folded child's window is hidden, so
;;; as a decoration its ring went off screen with it. As screen chrome it is
;;; four live strips on the strip's item, and closing the window takes them with
;;; it.

;;; A folded strip's ring (DEC-242, EX-4): a folded child's window is hidden, so
;;; as a decoration its ring went off screen with it. As screen chrome it is
;;; four live strips on the strip's item, and closing the window takes them with
;;; it.

(test a-folded-windows-four-ring-strips-are-live-and-go-with-the-window
  (let* ((plan (request-plan (lambda (rule) (list rule nil 'a 'b))
                             (lambda () (folded-request))
                             :layout #'share-v))
         (window (car (find 'a (plan-windows plan) :key #'car)))
         (items (remove-if-not (lambda (item)
                                 (eq window (chrome-key-window (chrome-item-key item))))
                               (strips-of plan)))
         (wm (chrome-test-wm))
         (live-p (lambda (item) (gethash (chrome-item-key item) (wm-chrome wm)))))
    (is (= 4 (length items)) "fixture: a folded window has no four rings")
    (unwind-protect
         (progn
           (applied wm (chrome-operations '() items))
           (is (every live-p items) "a folded window's ring is not live")
           (is (every (lambda (item) (chrome-surface-node (funcall live-p item))) items)
               "a folded window's ring has no node, so it cannot be raised")
           (let ((calls (requests-sent *applier-functions*
                                       (lambda ()
                                         (orrery.wm::destroy-window-chrome wm window)))))
             (is (null (live-chrome-keys-of wm :ring)) "a ring outlived its window")
             (is (= 4 (length (calls-named :destroy-shell-surface calls)))
                 "the four roles were not destroyed: ~S" calls)
             (is (= 4 (length (calls-named :destroy-node calls)))
                 "the four nodes were not destroyed: ~S" calls)))
      (release-chrome-buffers wm))))

(test river-closing-a-float-destroys-its-shadow-surfaces-live-and-unmapped
  (let* ((window (make-window :window-proxy :proxy))
         (other (make-window :window-proxy :other-proxy))
         (decoration (lambda () (make-instance 'rwm:river-decoration-v1)))
         (live-item (shadow-item window :edge :right))
         (unmapped-item (shadow-item window :layer 1 :edge :bottom))
         (kept-item (shadow-item other)))
    (multiple-value-bind (wm live)
        (wm-with-chrome :key (chrome-item-key live-item) :item live-item
                        :role (funcall decoration))
      (declare (ignore live))
      (push (make-chrome-surface :surface :unmapped-surface :role (funcall decoration)
                                 :item unmapped-item)
            (wm-unmapped wm))
      (setf (gethash (chrome-item-key kept-item) (wm-chrome wm))
            (make-chrome-surface :surface :kept-surface :role (funcall decoration)
                                 :item kept-item))
      (let ((calls (requests-sent *applier-functions*
                                  (lambda () (orrery.wm::destroy-window-chrome wm window)))))
        (is (= 2 (length (calls-named :destroy-decoration calls))) "calls were ~S" calls)
        (is (equal (list (chrome-item-key kept-item))
                   (live-chrome-keys-of wm :shadow))
            "only the other window's shadow stays live")
        (is (null (wm-unmapped wm)) "the unmapped shadow stayed")))))

;;; The pad dim's single-pixel buffer (SL-030 PHASE-07). Only a :pad-dim item,
;;; with both wp_viewporter and wp_single_pixel_buffer_manager_v1 bound, takes
;;; this path; every other item, or either global absent, keeps wl_shm.

(test pad-dim-colour-is-premultiplied-for-single-pixel-buffers
  (is (equal '(0 0 0 #x33333333)
             (multiple-value-list
              (premultiplied-rgba #x00000033))))
  (is (equal '(#x80808080 0 0 #x80808080)
             (multiple-value-list
              (premultiplied-rgba #xFF000080))))
  (is (equal '(#x40404040 #x20202020 #x10101010 #x80808080)
             (multiple-value-list
              (premultiplied-rgba #x80402080))))
  ;; 1 x 128 / 255 is 0.502: rounded half up to 1, where truncation gives 0.
  (is (equal '(#x01010101 0 0 #x80808080)
             (multiple-value-list (premultiplied-rgba #x01000080)))))

(test prepare-buffer-of-a-pad-dim-with-both-globals-uses-one-single-pixel-buffer
  (let* ((wm (dim-test-wm))
         (buffer nil)
         (calls (requests-sent
                 *applier-functions*
                 (lambda () (setf buffer (prepare-buffer wm (dim-item #x00000033))))
                 :results (constant-results
                           '((:create-u32-rgba-buffer . :single-pixel-buffer))))))
    (let ((creates (calls-named :create-u32-rgba-buffer calls)))
      (is (= 1 (length creates)) "calls were ~S" calls)
      (is (eq :single-pixel-buffers (second (first creates)))
          "the manager was ~S" (first creates))
      (is (equal '(0 0 0 #x33333333) (last (first creates) 4))
          "the channels were ~S" (first creates))
      (is (eq :single-pixel-buffer (buffer-proxy buffer))))
    (is (null (calls-named :memfd-create calls)) "memfd_create was sent: ~S" calls)
    (is (null (calls-named :mmap calls)) "mmap was sent: ~S" calls)
    (is (null (calls-named :create-pool calls)) "a pool was made: ~S" calls)
    (is (null (calls-named :create-buffer calls)) "a wl_shm buffer was made: ~S" calls)
    (is (and (null (buffer-pool buffer)) (null (buffer-fd buffer))
             (null (buffer-pointer buffer)))
        "a single-pixel buffer holds a pool, fd or mapping: ~S" buffer)))

(test prepare-buffer-of-a-pad-dim-without-both-single-pixel-globals-uses-wl-shm
  (dolist (case '((nil nil) (:viewporter nil) (nil :single-pixel-buffers)))
    (destructuring-bind (viewporter single-pixel-buffers) case
      (let* ((wm (with-single-pixel-globals (chrome-test-wm)
                    :viewporter viewporter
                    :single-pixel-buffers single-pixel-buffers))
             (buffer nil))
        (unwind-protect
             (let ((calls (requests-sent
                           *applier-requests*
                           (lambda () (setf buffer (prepare-buffer wm (dim-item))))
                           :results *constructor-results*)))
               (is (eq viewporter (orrery.wm::wm-viewporter wm)))
               (is (eq single-pixel-buffers
                       (orrery.wm::wm-single-pixel-buffers wm)))
               (is (null (calls-named :create-u32-rgba-buffer calls))
                   "~S: a dim took the single-pixel path" case)
               (is (= 1 (length (calls-named :create-pool calls)))
                   "~S: calls were ~S" case calls)
               (is (= 1 (length (calls-named :create-buffer calls)))
                   "~S: calls were ~S" case calls))
          (release-real-buffers buffer))))))

(test prepare-buffer-of-a-filled-ring-strip-keeps-wl-shm-with-single-pixel-globals
  (let* ((wm (dim-test-wm))
         (buffer nil))
    (unwind-protect
         (let ((calls (requests-sent
                       *applier-requests*
                       (lambda () (setf buffer (prepare-buffer wm (filled-ring-item))))
                       :results *constructor-results*)))
           (is (null (calls-named :create-u32-rgba-buffer calls))
               "a ring took the single-pixel path: ~S" calls)
           (is (= 1 (length (calls-named :create-pool calls))) "calls were ~S" calls)
           (is (= 1 (length (calls-named :create-buffer calls))) "calls were ~S" calls))
      (release-real-buffers buffer))))

(test give-chrome-role-makes-a-single-pixel-viewport-for-a-pad-dim-surface
  (let* ((wm (dim-test-wm))
         (chrome (make-chrome-surface :surface :surface :item (dim-item)))
         (calls (requests-sent
                 *applier-functions*
                 (lambda ()
                   (orrery.wm::give-chrome-role wm chrome (list :screen 0 0)))
                 :results *constructor-results*))
         (gets (calls-named :get-viewport calls)))
    (is (= 1 (length gets)) "calls were ~S" calls)
    (is (eq :viewporter (second (first gets))) "the request was ~S" (first gets))
    (is (eq :surface (fourth (first gets))) "the request was ~S" (first gets))
    (is (eq (third (first gets))
            (orrery.wm::chrome-surface-viewport chrome))
        "the slot does not hold the viewport")))

(test give-chrome-role-makes-no-single-pixel-viewport-without-globals-or-for-a-bar
  (dolist (case (list (list :without-globals (dim-item) nil nil)
                      (list :viewporter-only (dim-item) :viewporter nil)
                      (list :manager-only (dim-item) nil :single-pixel-buffers)
                      (list :bar-item (bar-item) :viewporter :single-pixel-buffers)))
    (destructuring-bind (label item viewporter single-pixel-buffers) case
      (let* ((wm (with-single-pixel-globals (chrome-test-wm)
                    :viewporter viewporter
                    :single-pixel-buffers single-pixel-buffers))
             (chrome (make-chrome-surface :surface :surface :item item))
             (calls (requests-sent
                     *applier-functions*
                     (lambda ()
                       (orrery.wm::give-chrome-role wm chrome (list :screen 0 0)))
                     :results *constructor-results*)))
        (is (null (calls-named :get-viewport calls))
            "~S: a viewport was made: ~S" label calls)
        (is (null (orrery.wm::chrome-surface-viewport chrome))
            "~S: the slot held a viewport" label)))))

(test emit-buffer-sets-a-single-pixel-viewport-destination-before-attach
  (let* ((role (make-instance 'rwm:river-shell-surface-v1))
         (chrome (make-chrome-surface :surface :surface :role role)))
    (setf (orrery.wm::chrome-surface-viewport chrome) :viewport)
    (is (equal (list '(:set-destination :viewport 30 12)
                     '(:attach :surface (:buffer :proxy) 0 0)
                     '(:damage :surface 0 0 30 12)
                     (list :shell-sync role)
                     '(:commit :surface))
               (requests-sent *applier-functions*
                              (lambda () (emit-buffer chrome (a-buffer) 30 12)))))))

(test emit-buffer-without-a-single-pixel-viewport-sets-no-destination
  (let* ((role (make-instance 'rwm:river-shell-surface-v1))
         (chrome (make-chrome-surface :surface :surface :role role)))
    (is (null (orrery.wm::chrome-surface-viewport chrome)))
    (is (equal (list '(:attach :surface (:buffer :proxy) 0 0)
                     '(:damage :surface 0 0 30 12)
                     (list :shell-sync role)
                     '(:commit :surface))
               (requests-sent *applier-functions*
                              (lambda () (emit-buffer chrome (a-buffer) 30 12)))))))

(test destroy-chrome-surface-destroys-a-pad-dim-single-pixel-viewport-before-the-surface
  (let ((chrome (make-chrome-surface :surface :surface :item (dim-item))))
    (setf (orrery.wm::chrome-surface-viewport chrome) :viewport)
    (let ((calls (requests-sent *applier-functions*
                                (lambda () (orrery.wm::destroy-chrome-surface chrome)))))
      (is (equal '(:destroy-viewport :destroy-surface) (kinds calls))
          "calls were ~S" calls)
      (is (equal '((:destroy-viewport :viewport)
                   (:destroy-surface :surface))
                 calls))
      (is (null (orrery.wm::chrome-surface-viewport chrome))
          "the destroyed viewport stayed in the slot"))))

(test free-buffer-of-a-pad-dim-single-pixel-buffer-destroys-only-its-wl-buffer
  (let* ((wm (dim-test-wm))
         (buffer nil))
    (requests-sent *applier-requests*
                   (lambda () (setf buffer (prepare-buffer wm (dim-item #x00000033))))
                   :results *constructor-results*)
    (is (and (null (buffer-pool buffer)) (null (buffer-fd buffer))
             (null (buffer-pointer buffer)))
        "a single-pixel buffer holds a pool, fd or mapping: ~S" buffer)
    (let ((calls (requests-sent *applier-functions*
                                (lambda () (orrery.wm::free-buffer buffer)))))
      (is (equal '(:destroy-buffer) (kinds calls)) "calls were ~S" calls)
      (is (null (calls-named :destroy-pool calls)))
      (is (null (calls-named :munmap calls)))
      (is (null (calls-named :close calls)))
      (is (buffer-cleared-p buffer)))))

;;; The message (SL-057): render shows it above everything until its time.

(defparameter *chrome-render-requests*
  (remove-duplicates (append *render-requests* *applier-requests*)
                     :key #'cdr)
  "What a render that makes chrome sends.")

(defun chrome-rendered (wm)
  "The requests one RENDER of WM sends, its chrome made over real shared memory."
  (requests-sent *chrome-render-requests* (lambda () (render wm))
                 :results *constructor-results*))

(defun message-surface (wm)
  "The live chrome surface of WM's message, or NIL."
  (gethash '(:message) (wm-chrome wm)))

(defun message-text (wm)
  "The text WM's message shows on screen, or NIL."
  (let ((surface (message-surface wm)))
    (and surface
         (second (first (steps-of :text (chrome-surface-item surface)))))))

(defmacro with-message-wm ((wm) &body body)
  "Run BODY with WM a test WM of one window in an 800x600 area, under the test's
own style and message time (STD-001); free its chrome buffers afterwards."
  `(let ((*style* (bare-float-style))
         (*message-seconds* 100)
         (,wm (with-stand-in-globals
               (layered-wm '(:a) :tiles '(:a) :floats '()))))
     (arranged ,wm)
     (unwind-protect (progn ,@body)
       (release-chrome-buffers ,wm))))

(test a-message-is-rendered-last-on-top-and-is-left-alone-at-rest
  (with-message-wm (wm)
    (show-message wm "one")
    (let ((calls (chrome-rendered wm)))
      (is (equal "one" (message-text wm)))
      (is (equal (chrome-surface-node (message-surface wm))
                 (car (last (placed-on-top calls))))
          "something was raised above the message"))
    (let* ((surface (message-surface wm))
           (objects (list (chrome-surface-surface surface)
                          (chrome-surface-role surface)
                          (chrome-surface-node surface))))
      (is (equal '() (remove-if-not (lambda (call)
                                      (and (not (eq :place-top (first call)))
                                           (intersection objects (rest call))))
                                    (chrome-rendered wm)))
          "the unchanged message was sent again"))))

(test a-newer-message-replaces-the-one-shown
  (with-message-wm (wm)
    (show-message wm "one")
    (chrome-rendered wm)
    (let ((surface (message-surface wm)))
      (show-message wm "another")
      (chrome-rendered wm)
      (is (equal "another" (message-text wm)))
      (is (eq surface (message-surface wm)) "a second surface was made"))))

(test a-message-is-one-line
  "What it is made of may hold line breaks: a name, a path, an attribute."
  (with-message-wm (wm)
    (show-message wm (format nil "one~%line"))
    (chrome-rendered wm)
    (is (equal "one line" (message-text wm)))))

(test a-message-goes-at-the-render-after-its-end
  (with-message-wm (wm)
    (show-message wm "one")
    (chrome-rendered wm)
    (let ((*message-seconds* -1))
      (show-message wm "over"))
    (chrome-rendered wm)
    (is (null (message-surface wm)))))

(test showing-a-message-asks-for-a-wake-at-its-end
  (with-message-wm (wm)
    (let ((before (get-internal-real-time)))
      (show-message wm "one")
      (destructuring-bind (seconds) (wakes-in wm before)
        (is (<= *message-seconds* seconds (1+ *message-seconds*)))))))

(test a-message-outlives-a-failed-unit
  (with-message-wm (wm)
    (let ((*wm* wm))
      (requests-sent '() (lambda ()
                           (call-unit "a failing unit"
                                      (lambda ()
                                        (show-message wm "kept")
                                        (error "orrery test: the unit fails"))))))
    (chrome-rendered wm)
    (is (equal "kept" (message-text wm)))))
