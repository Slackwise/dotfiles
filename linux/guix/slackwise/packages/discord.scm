;;; Version and hash are maintained by scripts/deb2guix.py.
(define-module (slackwise packages discord)
  #:use-module (guix gexp)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (nonguix build-system chromium-binary)
  #:use-module ((nonguix licenses) #:prefix license:))

(define-public discord
  (package
    (name "discord")
    (version "0.0.0")
    (source
     (origin
       (method url-fetch)
       (uri (string-append "https://dl.discordapp.net/apps/linux/" version "/discord-" version ".deb"))
       (file-name (string-append "discord_" version "_amd64.deb"))
       (sha256
        (base32 "0000000000000000000000000000000000000000000000000000"))))
    (supported-systems '("x86_64-linux"))
    (build-system chromium-binary-build-system)
    (arguments
     (list
      #:validate-runpath? #f
      #:wrapper-plan
      #~'(("lib/discord/Discord" (("out" "/lib/discord"))))
      #:phases
      #~(modify-phases %standard-phases
          (add-after 'binary-unpack 'setup-cwd
            (lambda _
              (mkdir-p "lib")
              (rename-file "usr/share/discord" "lib/discord")
              (when (file-exists? "usr/share")
                (copy-recursively "usr/share" "share"))
              (for-each
               (lambda (desktop)
                 (substitute* desktop
                   (("^Exec=[^ \n]*")
                    (string-append "Exec=" #$output "/bin/discord"))))
               (find-files "share" "\\.desktop$"))))
          (add-after 'install 'symlink-binary
            (lambda _
              (mkdir-p (string-append #$output "/bin"))
              (symlink (string-append #$output "/lib/discord/Discord")
                       (string-append #$output "/bin/discord")))))))
    (home-page "https://discord.com/")
    (synopsis "Voice, video and text chat")
    (description "Discord is a proprietary chat client, repackaged from the official .deb.")
    (license (license:nonfree "https://discord.com/terms"))))
