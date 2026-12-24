;;; Version and hash are maintained by scripts/deb2guix.py.
(define-module (slackwise packages vscode)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (nonguix build-system chromium-binary)
  #:use-module ((nonguix licenses) #:prefix license:))

(define-public vscode
  (package
    (name "vscode")
    (version "0.0.0")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://update.code.visualstudio.com/" version "/linux-deb-x64/stable"))
       (file-name (string-append "vscode_" version "_amd64.deb"))
       (sha256
        (base32 "0000000000000000000000000000000000000000000000000000"))))
    (supported-systems '("x86_64-linux"))
    (build-system chromium-binary-build-system)
    (arguments
     (list
      #:validate-runpath? #f
      #:wrapper-plan
      #~'(("lib/vscode/code" (("out" "/lib/vscode"))))
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'binary-unpack 'setup-cwd
            (lambda _
              (mkdir-p "lib")
              (rename-file "usr/share/code" "lib/vscode")
              (when (file-exists? "usr/share")
                (copy-recursively "usr/share" "share"))
              (for-each
               (lambda (desktop)
                 (substitute* desktop
                   (("^Exec=[^ \n]*")
                    (string-append "Exec=" #$output "/bin/code"))))
               (find-files "share" "\\.desktop$"))))
          (add-after 'install 'symlink-binary
            (lambda _
              (mkdir-p (string-append #$output "/bin"))
              (symlink (string-append #$output "/lib/vscode/code")
                       (string-append #$output "/bin/code")))))))
    (home-page "https://code.visualstudio.com/")
    (synopsis "Microsoft Visual Studio Code editor")
    (description "Visual Studio Code with Microsoft branding and the marketplace, repackaged from the official .deb.")
    (license (license:nonfree "https://code.visualstudio.com/license"))))
