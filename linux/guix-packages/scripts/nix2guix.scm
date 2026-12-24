#!/usr/bin/env -S guile -e main -s
!#
;;; nix2guix.scm -- port a Nixpkgs package to a Guix package definition.
;;;
;;;   nix2guix.scm NIXPKGS ATTR [-o FILE] [--fallback] [--from-json FILE]
;;;
;;; 1. Tries `guix import nix NIXPKGS/pkgs/top-level/all-packages.nix ATTR'.
;;; 2. If that fails (or --fallback is given), evaluates ATTR with `nix eval'
;;;    and writes a package skeleton: source (with the Nix SRI hash converted
;;;    to Guix base32), metadata, mapped inputs and a guessed build system.
;;;    Anything we cannot map is left as a TODO comment.
;;;
;;; --from-json reads the metadata JSON that step 2 would have produced
;;; (handy for testing without Nix).  Requires Guile and guile-json.

(use-modules (ice-9 popen)
             (ice-9 rdelim)
             (ice-9 match)
             (ice-9 format)
             (ice-9 textual-ports)
             (rnrs bytevectors)
             (srfi srfi-1)
             (srfi srfi-13)
             (json))


;;;
;;; Hash conversion (SRI "sha256-<base64>" -> Guix nix-base32).
;;;

(define %b64 "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")
(define %b32 "0123456789abcdfghijklmnpqrsvwxyz")

(define (base64->bytevector str)
  (let loop ((chars (string->list (string-trim-right str #\=)))
             (acc 0) (bits 0) (out '()))
    (match chars
      (() (u8-list->bytevector (reverse out)))
      ((c . rest)
       (let* ((acc (+ (* acc 64) (string-index %b64 c)))
              (bits (+ bits 6)))
         (if (>= bits 8)
             (let ((extra (- bits 8)))
               (loop rest (modulo acc (expt 2 extra)) extra
                     (cons (quotient acc (expt 2 extra)) out)))
             (loop rest acc bits out)))))))

(define (bytevector->nix-base32 bv)
  (let* ((len (bytevector-length bv))
         (n (quotient (+ (* len 8) 4) 5)))
    (list->string
     (map (lambda (i)
            (let* ((b (* i 5))
                   (j (quotient b 8))
                   (k (remainder b 8))
                   (c (logior (ash (bytevector-u8-ref bv j) (- k))
                              (if (< (+ j 1) len)
                                  (ash (bytevector-u8-ref bv (+ j 1)) (- 8 k))
                                  0))))
              (string-ref %b32 (logand c 31))))
          (iota n (- n 1) -1)))))

(define (sri->base32 sri)
  (match (string-split sri #\-)
    (("sha256" b64) (bytevector->nix-base32 (base64->bytevector b64)))
    (_ #f)))


;;;
;;; Nixpkgs -> Guix lookups.
;;;

;; Nixpkgs attribute -> Guix package name.  Extend as you port more.
(define %package-map
  '(("alsa-lib" . "alsa-lib") ("at-spi2-atk" . "at-spi2-core")
    ("at-spi2-core" . "at-spi2-core") ("atk" . "atk") ("cairo" . "cairo")
    ("cups" . "cups") ("curl" . "curl") ("dbus" . "dbus")
    ("expat" . "expat") ("fontconfig" . "fontconfig")
    ("freetype" . "freetype") ("gdk-pixbuf" . "gdk-pixbuf")
    ("glib" . "glib") ("glibc" . "glibc") ("gtk3" . "gtk+") ("gtk4" . "gtk")
    ("libdrm" . "libdrm") ("libglvnd" . "libglvnd") ("libnotify" . "libnotify")
    ("libpulseaudio" . "pulseaudio") ("libsecret" . "libsecret")
    ("libuuid" . "util-linux") ("libxkbcommon" . "libxkbcommon")
    ("libX11" . "libx11") ("libXScrnSaver" . "libxscrnsaver")
    ("libXcomposite" . "libxcomposite") ("libXcursor" . "libxcursor")
    ("libXdamage" . "libxdamage") ("libXext" . "libxext")
    ("libXfixes" . "libxfixes") ("libXi" . "libxi")
    ("libXrandr" . "libxrandr") ("libXrender" . "libxrender")
    ("libXtst" . "libxtst") ("libxcb" . "libxcb") ("libxkbfile" . "libxkbfile")
    ("libxshmfence" . "libxshmfence") ("mesa" . "mesa") ("nspr" . "nspr")
    ("nss" . "nss") ("openssl" . "openssl") ("pango" . "pango")
    ("pipewire" . "pipewire") ("systemd" . "eudev") ("udev" . "eudev")
    ("vulkan-loader" . "vulkan-loader") ("wayland" . "wayland")
    ("zlib" . "zlib") ("xz" . "xz") ("bzip2" . "bzip2") ("libpng" . "libpng")
    ("libjpeg" . "libjpeg-turbo") ("sqlite" . "sqlite") ("pcre2" . "pcre2")
    ("pkg-config" . "pkg-config") ("cmake" . "cmake") ("meson" . "meson")
    ("ninja" . "ninja") ("gettext" . "gettext-minimal")
    ("autoconf" . "autoconf") ("automake" . "automake") ("libtool" . "libtool")
    ("perl" . "perl") ("python3" . "python") ("which" . "which")
    ("makeWrapper" . #f) ("autoPatchelfHook" . #f) ("dpkg" . #f)
    ("wrapGAppsHook3" . #f) ("wrapGAppsHook4" . #f) ("copyDesktopItems" . #f)
    ("autoreconfHook" . #f) ("removeReferencesTo" . #f)))

;; Nix license id (SPDX or shortName) -> Guix (guix licenses) variable.
(define %license-map
  '(("MIT" . "expat") ("mit" . "expat") ("ISC" . "isc") ("isc" . "isc")
    ("GPL-2.0-only" . "gpl2") ("GPL-2.0-or-later" . "gpl2+")
    ("GPL-3.0-only" . "gpl3") ("GPL-3.0-or-later" . "gpl3+")
    ("gpl2Only" . "gpl2") ("gpl2Plus" . "gpl2+")
    ("gpl3Only" . "gpl3") ("gpl3Plus" . "gpl3+")
    ("LGPL-2.1-or-later" . "lgpl2.1+") ("LGPL-3.0-or-later" . "lgpl3+")
    ("LGPL-2.1-only" . "lgpl2.1") ("LGPL-3.0-only" . "lgpl3")
    ("AGPL-3.0-only" . "agpl3") ("AGPL-3.0-or-later" . "agpl3+")
    ("Apache-2.0" . "asl2.0") ("asl20" . "asl2.0")
    ("BSD-2-Clause" . "bsd-2") ("BSD-3-Clause" . "bsd-3")
    ("bsd2" . "bsd-2") ("bsd3" . "bsd-3")
    ("MPL-2.0" . "mpl2.0") ("mpl20" . "mpl2.0")
    ("Unlicense" . "unlicense") ("unlicense" . "unlicense")))

(define %unfree-names '("unfree" "unfreeRedistributable" "Unfree"))

;; Nixpkgs native-build-input hints -> Guix build system module/name.
(define (guess-build-system native-inputs binary?)
  (cond (binary? '("(nonguix build-system binary)" . "binary-build-system"))
        ((member "meson" native-inputs)
         '("(guix build-system meson)" . "meson-build-system"))
        ((member "cmake" native-inputs)
         '("(guix build-system cmake)" . "cmake-build-system"))
        (else '("(guix build-system gnu)" . "gnu-build-system"))))


;;;
;;; Getting package metadata out of Nix.
;;;

(define (nix-expression nixpkgs attr)
  (string-append "let p = (import " nixpkgs " {})." attr ";
  isD = x: builtins.isAttrs x;
  nm = x: if isD x then (x.pname or x.name or \"?\") else \"?\";
  lic = l: if builtins.isList l then builtins.concatMap lic l
           else if isD l then [ (l.spdxId or l.shortName or \"?\") ] else [];
  src = p.src or {};
in {
  pname = p.pname or (builtins.parseDrvName p.name).name;
  version = p.version or \"\";
  description = p.meta.description or \"\";
  homepage = p.meta.homepage or \"\";
  license = lic (p.meta.license or []);
  srcUrls = src.urls or (if src ? url then [ src.url ] else []);
  srcHash = src.outputHash or \"\";
  owner = src.owner or \"\";
  repo = src.repo or \"\";
  rev = src.rev or \"\";
  buildInputs = map nm (p.buildInputs or []);
  nativeBuildInputs = map nm (p.nativeBuildInputs or []);
}"))

(define (run program . args)
  "Run PROGRAM; return (STATUS . STDOUT) or #f if it can't be started."
  (catch #t
    (lambda ()
      (let* ((port (apply open-pipe* OPEN_READ program args))
             (out (get-string-all port))
             (status (close-pipe port)))
        (cons (status:exit-val status) out)))
    (lambda _ #f)))

(define (try-guix-import nixpkgs attr)
  (setenv "NIX_REMOTE" "daemon")
  (match (run "guix" "import" "nix"
              (string-append nixpkgs "/pkgs/top-level/all-packages.nix") attr)
    ((0 . out) (and (string-contains out "(package") out))
    (_ #f)))

(define (nix-eval nixpkgs attr)
  (match (run "nix" "--extra-experimental-features" "nix-command"
              "eval" "--impure" "--json" "--expr" (nix-expression nixpkgs attr))
    ((0 . out) (call-with-input-string out json->scm))
    (_ (format (current-error-port) "nix eval failed for ~a~%" attr)
       (exit 1))))

(define (jref obj key)
  (match (assoc key obj)
    ((_ . v) (if (eq? v 'null) "" v))
    (_ "")))

(define (jlist obj key)
  (let ((v (jref obj key)))
    (cond ((vector? v) (vector->list v))
          ((list? v) v)
          (else '()))))


;;;
;;; Emitting Guix.
;;;

(define (quote-str s) (format #f "~s" s))

(define (version-aware s version)
  "Return Scheme source for the string S with VERSION factored out."
  (if (and (not (string-null? version)) (string-contains s version))
      (let ((i (string-contains s version)))
        (format #f "(string-append ~s version ~s)"
                (substring s 0 i)
                (substring s (+ i (string-length version)))))
      (quote-str s)))

(define (emit-source meta)
  (let* ((version (jref meta "version"))
         (hash (or (sri->base32 (jref meta "srcHash"))
                   "TODO-no-sha256-hash-found"))
         (owner (jref meta "owner"))
         (repo (jref meta "repo"))
         (rev (jref meta "rev"))
         (urls (jlist meta "srcUrls")))
    (cond
     ((and (not (string-null? owner)) (not (string-null? repo)))
      (format #f "    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url ~s)
             (commit ~a)))
       (file-name (git-file-name name version))
       (sha256
        (base32 ~s)))) ; NAR hash of the checkout, as for Guix git-fetch"
              (string-append "https://github.com/" owner "/" repo)
              (cond ((string=? rev (string-append "v" version))
                     "(string-append \"v\" version)")
                    ((string=? rev version) "version")
                    (else (quote-str rev)))
              hash))
     ((pair? urls)
      (format #f "    (source
     (origin
       (method url-fetch)
       (uri ~a)
       (sha256
        (base32 ~s))))"
              (version-aware (car urls) version) hash))
     (else "    (source #f) ; TODO: no source found"))))

(define (emit-license names)
  (define (one n)
    (cond ((member n %unfree-names)
           "(nonfree:nonfree \"TODO-license-url\")")
          ((assoc-ref %license-map n)
           => (lambda (v) (string-append "license:" v)))
          (else "#f")))
  (match names
    (() "#f")
    ((n) (one n))
    (_ (string-append "(list " (string-join (map one names) " ") ")"))))

(define (emit-inputs names)
  "Return (VALUES SPECS UNMAPPED)."
  (let loop ((names (delete-duplicates names)) (specs '()) (todo '()))
    (match names
      (() (values (reverse specs) (reverse todo)))
      ((n . rest)
       (match (assoc n %package-map)
         ((_ . #f) (loop rest specs todo))        ; Nix-only hook, drop
         ((_ . spec) (loop rest (cons spec specs) todo))
         (#f (loop rest specs (cons n todo))))))))

(define (emit-package meta)
  (let* ((name (jref meta "pname"))
         (version (jref meta "version"))
         (native (jlist meta "nativeBuildInputs"))
         (all-native-names native)
         (binary? (or (member "autoPatchelfHook" native)
                      (member "dpkg" native)))
         (build-system (guess-build-system all-native-names binary?))
         (unfree? (any (lambda (l) (member l %unfree-names))
                       (jlist meta "license"))))
    (call-with-values
        (lambda () (emit-inputs (jlist meta "buildInputs")))
      (lambda (specs todo)
        (call-with-values
            (lambda () (emit-inputs native))
          (lambda (nspecs ntodo)
            (string-append
             ";;; Generated by nix2guix.scm from Nixpkgs; review before use.\n"
             (format #f "(define-module (slackwise packages ~a)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix download)
  #:use-module (guix git-download)
  #:use-module (gnu packages)
  #:use-module ~a
  #:use-module ((guix licenses) #:prefix license:)~a)

(define-public ~a
  (package
    (name ~s)
    (version ~s)
~a
    (build-system ~a)
    (arguments
     (list)) ; TODO: port configure flags/phases from the Nix expression
~a~a    (home-page ~s)
    (synopsis ~s)
    (description ~s)
    (license ~a)))
"
                     name (car build-system)
                     (if unfree?
                         "\n  #:use-module ((nonguix licenses) #:prefix nonfree:)"
                         "")
                     name name version
                     (emit-source meta)
                     (cdr build-system)
                     (if (null? nspecs) ""
                         (format #f "    (native-inputs
     (map specification->package '~s))\n" nspecs))
                     (if (null? specs) ""
                         (format #f "    (inputs
     (map specification->package '~s))\n" specs))
                     (jref meta "homepage")
                     (jref meta "description")
                     (jref meta "description")
                     (emit-license (jlist meta "license")))
             (if (or (pair? todo) (pair? ntodo))
                 (format #f ";; TODO: unmapped Nixpkgs inputs: ~a~%"
                         (string-join (append ntodo todo) " "))
                 "")
             (let ((bad (filter (lambda (l)
                                  (not (or (member l %unfree-names)
                                           (assoc l %license-map))))
                                (jlist meta "license"))))
               (if (pair? bad)
                   (format #f ";; TODO: map licenses: ~a~%"
                           (string-join bad " "))
                   "")))))))))


;;;
;;; Entry point.
;;;

(define (usage)
  (display "Usage: nix2guix.scm NIXPKGS ATTR [-o FILE] [--fallback] [--from-json FILE]\n"
           (current-error-port))
  (exit 2))

(define (main args)
  (let loop ((rest (cdr args)) (pos '()) (out #f) (fallback? #f) (json #f))
    (match rest
      (("-o" file . more) (loop more pos file fallback? json))
      (("--fallback" . more) (loop more pos out #t json))
      (("--from-json" file . more) (loop more pos out fallback? file))
      ((arg . more) (loop more (cons arg pos) out fallback? json))
      (()
       (let* ((pos (reverse pos))
              (nixpkgs (and (pair? pos) (car pos)))
              (attr (and (= (length pos) 2) (cadr pos)))
              (result
               (cond
                (json (emit-package (call-with-input-file json json->scm)))
                ((not (and nixpkgs attr)) (usage))
                ((and (not fallback?) (try-guix-import nixpkgs attr)))
                (else (emit-package (nix-eval nixpkgs attr))))))
         (if out
             (call-with-output-file out (lambda (p) (display result p)))
             (display result)))))))
