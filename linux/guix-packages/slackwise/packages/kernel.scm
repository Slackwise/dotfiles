;;; Linux kernel for fragwise: nonguix `linux' (with blobs) + CachyOS BORE
;;; scheduler, built for Arrow Lake (Core Ultra 285K).

(define-module (slackwise packages kernel)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix utils)
  #:use-module (guix git-download)
  #:use-module (gnu packages linux)
  #:use-module (nongnu packages linux)
  #:use-module (srfi srfi-1)
  #:export (%cpu-march
            linux-cachyos))

;; Resolved by GCC on the build machine, so these must be built on fragwise
;; itself (don't use or offload to other builders/substitutes).
(define %cpu-march "native")

(define cachyos-kernel-patches
  (let ((commit "54512f714f1a14813933fa7d3974fa47d09783ca"))
    (origin
      (method git-fetch)
      (uri (git-reference
            (url "https://github.com/CachyOS/kernel-patches")
            (commit commit)))
      (file-name (git-file-name "cachyos-kernel-patches" (string-take commit 7)))
      (sha256
       (base32 "06mxfr15361aqd0b86hqbnls2fh97ip3dzj4hb9grx1qjnm9gxpv")))))

;; CachyOS keeps one patch directory per kernel series (e.g. "7.0"); pick the
;; one matching nonguix's `linux'.  If it doesn't exist for your series, bump
;; the commit/hash above or pin a different base kernel.
(define (series version)
  (string-join (take (string-split version #\.) 2) "."))

(define linux-with-bore
  (let ((source (package-source linux)))
    (package
      (inherit linux)
      (source
       (origin
         (inherit source)
         (patches
          (append (origin-patches source)
                  (list (file-append cachyos-kernel-patches "/"
                                     (series (package-version linux))
                                     "/sched/0001-bore-cachy.patch")))))))))

(define linux-cachyos
  (let ((base (customize-linux
               #:name "linux-cachyos"
               #:linux linux-with-bore
               #:configs '("CONFIG_SCHED_BORE=y"
                           "CONFIG_PREEMPT=y"
                           "# CONFIG_PREEMPT_VOLUNTARY is not set"
                           "CONFIG_HZ_1000=y"
                           "CONFIG_HZ=1000"
                           "CONFIG_X86_INTEL_PSTATE=y"))))
    (package
      (inherit base)
      (arguments
       (substitute-keyword-arguments (package-arguments base)
         ((#:make-flags flags #~'())
          #~(cons* #$(string-append "KCFLAGS=-O2 -march=" %cpu-march)
                   #$flags)))))))
