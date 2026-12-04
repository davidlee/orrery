;;;; Shared memory: anonymous files and their mappings, from libc.
;;;;
;;;; The compositor shares chrome buffers through a memfd. These are bare
;;;; libc calls: the Lisp names for `ftruncate` and `close` are `%`-prefixed
;;;; because the plain names are locked CL symbols. libc is already loaded.

(in-package #:orrery.foreign)

(defconstant +mfd-cloexec+ 1)
(defconstant +prot-read+ 1)
(defconstant +prot-write+ 2)
(defconstant +map-shared+ 1)

(defcfun "memfd_create" :int
  (name :string)
  (flags :unsigned-int))

(defcfun ("ftruncate" %ftruncate) :int
  (fd :int)
  (size :int64))

(defcfun "mmap" :pointer
  (address :pointer)
  (size :size)
  (protection :int)
  (flags :int)
  (fd :int)
  (offset :int64))

(defcfun "munmap" :int
  (address :pointer)
  (size :size))

(defcfun ("close" %close) :int
  (fd :int))

(defconstant +map-failed-address+
  (1- (expt 2 (* 8 (foreign-type-size :pointer))))
  "mmap's failure value, (void *) -1: all ones at the pointer size.")

(defun map-failed-p (pointer)
  "True when POINTER is mmap's failure value, (void *) -1."
  (= (pointer-address pointer) +map-failed-address+))
