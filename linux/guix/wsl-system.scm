(use-modules (gnu)
             (gnu system images wsl2))

(operating-system
 (inherit (make-wsl-os #:user "slackwise" #:hostname "guix-wsl"))
 (timezone "America/Chicago")
 (locale "en_US.utf8"))
