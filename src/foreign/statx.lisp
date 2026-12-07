;;;; statx: one file's type, device, inode and ctime, from libc.
;;;;
;;;; The struct is `<linux/stat.h>`'s, whose layout is fixed: 0x100 bytes on
;;;; every Linux architecture. Every slot read here has an explicit offset, and
;;;; the load-time size check below catches a struct that does not match it. The
;;;; call follows links: statx's flags are 0, not AT_SYMLINK_NOFOLLOW. libc is
;;;; already loaded.

(in-package #:orrery.foreign)

(defconstant +at-fdcwd+ -100
  "statx's dirfd for a pathname resolved from the process's directory.")

(defconstant +statx-follow-links+ 0
  "statx's flags for following a link, as stat does.")

(defconstant +statx-type+ #x1
  "The mask bit for stx_mode, whose top octet is the file's type.")

(defconstant +statx-ctime+ #x80
  "The mask bit for stx_ctime.")

(defconstant +statx-ino+ #x100
  "The mask bit for stx_ino.")

(defconstant +s-ifmt+ #o170000
  "The stx_mode bits holding the file's type.")

;;; A struct statx_timestamp: seconds and nanoseconds, then padding.
(defcstruct statx-timestamp
  (seconds :int64 :offset 0)
  (nanoseconds :uint32 :offset 8)
  (reserved :int32 :offset 12))

;;; A struct statx, 256 bytes: every slot up to the device numbers at its offset
;;; in <linux/stat.h>, then spare bytes out to the struct's size.
(defcstruct statx
  (mask :uint32 :offset 0)
  (blksize :uint32 :offset 4)
  (attributes :uint64 :offset 8)
  (nlink :uint32 :offset 16)
  (uid :uint32 :offset 20)
  (gid :uint32 :offset 24)
  (mode :uint16 :offset 28)
  (spare0 :uint16 :offset 30)
  (ino :uint64 :offset 32)
  (size :uint64 :offset 40)
  (blocks :uint64 :offset 48)
  (attributes-mask :uint64 :offset 56)
  (atime (:struct statx-timestamp) :offset 64)
  (btime (:struct statx-timestamp) :offset 80)
  (ctime (:struct statx-timestamp) :offset 96)
  (mtime (:struct statx-timestamp) :offset 112)
  (rdev-major :uint32 :offset 128)
  (rdev-minor :uint32 :offset 132)
  (dev-major :uint32 :offset 136)
  (dev-minor :uint32 :offset 140)
  (spare :uint8 :count 112 :offset 144))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (unless (= 256 (foreign-type-size '(:struct statx)))
    (error "(:struct statx) is ~D bytes, not the 256 the kernel's is"
           (foreign-type-size '(:struct statx)))))

(defcfun "statx" :int
  (dirfd :int)
  (pathname :string)
  (flags :int)
  (mask :unsigned-int)
  (buffer :pointer))

(defun file-type (mode)
  "The keyword naming the type of a file whose stx_mode is MODE: :socket,
:link, :regular, :block, :directory, :character, :fifo, else :unknown."
  (case (logand mode +s-ifmt+)
    (#o140000 :socket)
    (#o120000 :link)
    (#o100000 :regular)
    (#o060000 :block)
    (#o040000 :directory)
    (#o020000 :character)
    (#o010000 :fifo)
    (t :unknown)))

(defun device-number (major minor)
  "MAJOR and MINOR as one device number, in glibc's makedev encoding: the
number sb-posix:stat-dev gives for the same device."
  (logior (ash (logand major #xfffff000) 32)
          (ash (logand major #xfff) 8)
          (ash (logand minor #xffffff00) 12)
          (logand minor #xff)))

(defun file-status (path)
  "The type, device, inode and last status change of the file the string
PATH names, as five values: a type keyword (see FILE-TYPE), the device and
inode numbers, and the seconds and nanoseconds of its ctime. A link is
followed. NIL when statx fails or the
kernel filled in fewer fields than were asked for."
  (with-foreign-object (buffer '(:struct statx))
    (let ((requested (logior +statx-type+ +statx-ino+ +statx-ctime+)))
      (when (zerop (statx +at-fdcwd+ path +statx-follow-links+
                          requested buffer))
        (let ((mask (foreign-slot-value buffer '(:struct statx) 'mask)))
          (when (= requested (logand mask requested))
            (let ((ctime (foreign-slot-pointer buffer '(:struct statx) 'ctime)))
              (values (file-type (foreign-slot-value buffer '(:struct statx) 'mode))
                      (device-number
                       (foreign-slot-value buffer '(:struct statx) 'dev-major)
                       (foreign-slot-value buffer '(:struct statx) 'dev-minor))
                      (foreign-slot-value buffer '(:struct statx) 'ino)
                      (foreign-slot-value ctime '(:struct statx-timestamp) 'seconds)
                      (foreign-slot-value ctime '(:struct statx-timestamp)
                                          'nanoseconds)))))))))
