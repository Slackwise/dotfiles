;;; Shared base for every machine: locale, the slackwise user, Vim, nonguix.
;;; Machines `inherit' from `%core-operating-system' and supply their own
;;; host-name, bootloader, file-systems and services.

(define-module (slackwise system core)
  #:use-module (gnu)
  #:use-module (gnu packages vim)
  #:use-module (gnu packages version-control)
  #:use-module (gnu packages tls)
  #:use-module (gnu services base)
  #:use-module (nonguix transformations)
  #:export (%core-operating-system
            %core-packages
            %core-services
            %core-user
            nonguix-guix-setup))

(define %core-user
  (user-account
   (name "slackwise")
   (comment "Slackwise")
   (group "users")
   (home-directory "/home/slackwise")
   (supplementary-groups '("wheel" "netdev" "audio" "video"))))

(define %core-packages
  (list vim git nss-certs))

;; Services every machine gets, on top of its own base/desktop services.
(define %core-services
  (list (simple-service 'default-editor session-environment-service-type
                        '(("EDITOR" . "vim")
                          ("VISUAL" . "vim")))))

;; Authorizes the nonguix substitute server and adds the channel to
;; /etc/guix/channels.scm.  The first `guix system reconfigure' after adding it
;; should pass --substitute-urls='https://substitutes.nonguix.org https://ci.guix.gnu.org'
;; and the key must be authorized, see the README.
(define nonguix-guix-setup (nonguix-transformation-guix))

(define %core-operating-system
  (operating-system
    (locale "en_US.utf8")
    (timezone "America/Chicago")
    (keyboard-layout (keyboard-layout "us"))
    (host-name "core")
    (users (cons %core-user %base-user-accounts))
    (packages (append %core-packages %base-packages))
    (services %base-services)
    ;; Placeholders; every machine must override these.
    (bootloader (bootloader-configuration
                 (bootloader grub-efi-bootloader)
                 (targets (list "/boot/efi"))))
    (file-systems (cons (file-system
                          (mount-point "/")
                          (device (file-system-label "root"))
                          (type "ext4"))
                        %base-file-systems))))
