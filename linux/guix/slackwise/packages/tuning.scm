;;; Rebuild selected packages with -march for the Core Ultra 285K.
;;; Guix's `--tune' only affects packages flagged tunable, so we inject the
;;; flags ourselves for the Wayland/GNOME/gaming stack.

(define-module (slackwise packages tuning)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix utils)
  #:use-module (guix transformations)
  #:use-module (guix build-system)
  #:use-module (srfi srfi-1)
  #:use-module (slackwise packages kernel)
  #:export (tune-package
            tune-packages))

(define (tune-package pkg)
  "Return PKG built with -march=%cpu-march, or PKG itself when its build
system has no configure phase we can hook."
  (if (memq (build-system-name (package-build-system pkg))
            '(gnu meson cmake))
      (package
        (inherit pkg)
        (arguments
         (substitute-keyword-arguments (package-arguments pkg)
           ((#:phases phases #~%standard-phases)
            #~(modify-phases #$phases
                (add-before 'configure 'set-native-tuning
                  (lambda _
                    (let ((flags #$(string-append " -O2 -march=" %cpu-march)))
                      (for-each (lambda (var)
                                  (setenv var (string-append
                                               (or (getenv var) "") flags)))
                                '("CFLAGS" "CXXFLAGS"))))))))))
      pkg))

(define (tune-packages names)
  "Return a procedure rewriting a package so every dependency named in NAMES
is replaced by its tuned variant."
  (package-input-rewriting/spec
   (map (lambda (name) (cons name tune-package)) names)))
