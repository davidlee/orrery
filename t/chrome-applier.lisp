(in-package #:orrery/tests)

(def-suite* chrome-applier :in :unit)

;;; Helpers. The applier's allocation and request functions are replaced with
;;; recorders, so no test needs a compositor or touches shared memory.

(defparameter *applier-calls*
  '((:memfd-create . memfd-create)
    (:ftruncate . %ftruncate)
    (:mmap . mmap)
    (:munmap . munmap)
    (:close . %close)
    (:create-pool . com.andrewsoutar.cl-wayland-client:wl-shm-create-pool)
    (:create-buffer . com.andrewsoutar.cl-wayland-client:wl-shm-pool-create-buffer)
    (:destroy-buffer . com.andrewsoutar.cl-wayland-client:wl-buffer-destroy)
    (:destroy-pool . com.andrewsoutar.cl-wayland-client:wl-shm-pool-destroy)
    (:attach . com.andrewsoutar.cl-wayland-client:wl-surface-attach)
    (:damage . com.andrewsoutar.cl-wayland-client:wl-surface-damage)
    (:commit . com.andrewsoutar.cl-wayland-client:wl-surface-commit)
    (:decoration-sync . rwm:river-decoration-v1-sync-next-commit)
    (:shell-sync . rwm:river-shell-surface-v1-sync-next-commit)
    (:set-position . rwm:river-node-v1-set-position)
    (:destroy-node . rwm:river-node-v1-destroy)
    (:destroy-decoration . rwm:river-decoration-v1-destroy)
    (:destroy-shell-surface . rwm:river-shell-surface-v1-destroy)
    (:destroy-surface . com.andrewsoutar.cl-wayland-client:wl-surface-destroy))
  "The functions the applier's buffer code calls, by the keyword a recording
names them with.")

(defun call-recording (thunk &key results signals)
  "Call THUNK with every function of *APPLIER-CALLS* recording instead of doing
its work; return the calls, oldest first, each (KEYWORD . ARGUMENTS). A call
returns what RESULTS, an alist of keyword and value, gives for its keyword,
else NIL; a call whose keyword is in SIGNALS is recorded, then signals an
error. An error THUNK signals is returned as the last call, (:error)."
  (let ((calls '()))
    (call-with-rule-functions
     (loop for (keyword . symbol) in *applier-calls*
           collect (let ((keyword keyword))
                     (cons symbol
                           (lambda (&rest arguments)
                             (push (cons keyword arguments) calls)
                             (when (member keyword signals)
                               (error "orrery test: ~S was made to fail." keyword))
                             (cdr (assoc keyword results))))))
     (lambda ()
       (handler-case (funcall thunk)
         (error () (push (list :error) calls)))))
    (nreverse calls)))

(defun calls-named (keyword calls)
  "The calls of CALLS recorded under KEYWORD."
  (remove-if-not (lambda (call) (eq keyword (first call))) calls))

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
          do (is (equal '((:error))
                        (call-recording
                         (lambda () (prepare-buffer wm (sized-item width height)))))
                 "~Sx~S: expected an error and no allocation or request"
                 width height))))

(test prepare-buffer-lets-the-largest-width-through-to-allocation
  (let* ((wm (make-test-wm))
         (calls (call-recording
                 (lambda () (prepare-buffer wm (sized-item 32767 1)))
                 :results '((:memfd-create . -1)))))
    (is (= 1 (length (calls-named :memfd-create calls)))
        "a 32767x1 item reaches memfd_create")
    (is (null (calls-named :create-pool calls))
        "the failed memfd_create ends the allocation")
    (is (equal '(:error) (car (last calls)))
        "the failed memfd_create signals")))

;;; emit-buffer

(defun emitted (role buffer width height)
  "The calls emit-buffer makes for a chrome-surface of surface :SURFACE and ROLE."
  (call-recording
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
          do (is (equal '((:error)) (emitted role (a-buffer) width height))
                 "~Sx~S: expected an error and no request" width height))))

;;; release-buffer

(defun wm-with-chrome (&key (key (list :bar 0)) current retired unmapped
                         (role :role) node)
  "A test WM whose live table holds a chrome-surface under KEY, of ROLE and
NODE, with the buffers CURRENT and RETIRED; with UNMAPPED true the
chrome-surface is on the unmapped list instead. Two values: the WM and the
chrome-surface."
  (let ((wm (make-test-wm))
        (chrome (make-chrome-surface :surface :surface :role role :node node
                                     :buffer current :retired retired)))
    (if unmapped
        (push chrome (wm-unmapped wm))
        (setf (gethash key (wm-chrome wm)) chrome))
    (values wm chrome)))

(defun released (wm buffer)
  "The calls release-buffer makes for the proxy of BUFFER."
  (call-recording (lambda () (release-buffer wm (buffer-proxy buffer)))))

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
                   (mapcar #'first calls)))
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
CALL-RECORDING takes them."
  (let ((wm (make-test-wm)))
    (call-recording (lambda () (prepare-buffer wm (sized-item 4 4)))
                    :results results :signals signals)))

(defun map-failed-pointer ()
  "mmap's failure value, as the pointer it returns."
  (cffi:make-pointer orrery.foreign::+map-failed-address+))

(test prepare-buffer-closes-the-memfd-once-when-ftruncate-fails
  (let ((calls (prepare-failing :results '((:memfd-create . 7) (:ftruncate . -1)))))
    (is (equal '(:memfd-create :ftruncate :close :error) (mapcar #'first calls))
        "calls were ~S" (mapcar #'first calls))
    (is (equal '((:close 7)) (calls-named :close calls)))))

(test prepare-buffer-closes-the-memfd-and-does-not-unmap-when-mmap-fails
  (let ((calls (prepare-failing :results `((:memfd-create . 7) (:ftruncate . 0)
                                           (:mmap . ,(map-failed-pointer))))))
    (is (equal '(:memfd-create :ftruncate :mmap :close :error) (mapcar #'first calls))
        "calls were ~S" (mapcar #'first calls))
    (is (equal '((:close 7)) (calls-named :close calls)))
    (is (null (calls-named :munmap calls)))))

(test prepare-buffer-frees-pool-mapping-and-memfd-in-reverse-when-create-buffer-fails
  (let ((calls (prepare-failing :results `((:memfd-create . 7) (:ftruncate . 0)
                                           (:mmap . ,(cffi:make-pointer 4096))
                                           (:create-pool . (:the :pool)))
                                :signals '(:create-buffer))))
    (is (equal '(:memfd-create :ftruncate :mmap :create-pool :create-buffer
                 :destroy-pool :munmap :close :error)
               (mapcar #'first calls))
        "calls were ~S" (mapcar #'first calls))
    (is (equal '((:destroy-pool (:the :pool))) (calls-named :destroy-pool calls)))
    (is (null (calls-named :destroy-buffer calls)))))

;;; Buffer ownership (EX-5)

(defun frees-p (calls)
  "True when CALLS, as call keywords, are the four frees of one buffer."
  (equal '(:destroy-buffer :destroy-pool :munmap :close) (mapcar #'first calls)))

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
      (let ((calls (call-recording
                    (lambda ()
                      (call-with-rule-functions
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
                 (mapcar #'first calls)))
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
                 (mapcar #'first calls)))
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
        (let ((calls (call-recording (lambda () (destroy-all-chrome wm)))))
          (is (equal '(:destroy-decoration :destroy-surface
                       :destroy-buffer :destroy-pool :munmap :close
                       :destroy-buffer :destroy-pool :munmap :close
                       :destroy-node :destroy-shell-surface :destroy-surface
                       :destroy-buffer :destroy-pool :munmap :close)
                     (mapcar #'first calls))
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
         (calls (call-recording (lambda () (orrery.wm::free-buffer buffer) (orrery.wm::free-buffer buffer)))))
    (is (frees-p calls) "calls were ~S" calls)))

(test destroying-a-surface-whose-buffer-was-freed-frees-nothing-more
  (let ((buffer (a-buffer)))
    (call-recording (lambda () (orrery.wm::free-buffer buffer)))
    (let ((wm (wm-with-chrome :current buffer
                              :role (make-instance 'rwm:river-decoration-v1))))
      (is (equal '(:destroy-decoration :destroy-surface)
                 (mapcar #'first (call-recording (lambda () (destroy-all-chrome wm)))))))))
