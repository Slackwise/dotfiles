;;; netwise: headless server.
;;; guix system -L linux/guix reconfigure linux/guix/netwise.guix.scm

(use-modules (gnu)
             (slackwise system core))
(use-service-modules networking ssh)

(define netwise
  (operating-system
    (inherit %core-operating-system)
    (host-name "netwise")

    (services
     (append (list (service dhcp-client-service-type)
                   (service openssh-service-type))
             %core-services
             %base-services))

    ;; For hardware that needs blobs, opt in to the nonguix kernel:
    ;;   (use-modules (nonguix transformations))
    ;;   ((nonguix-transformation-linux) netwise)

    (bootloader (bootloader-configuration
                 (bootloader grub-efi-bootloader)
                 (targets (list "/boot/efi"))
                 (keyboard-layout (keyboard-layout "us"))))
    (swap-devices (list (swap-space
                         (target (uuid
                                  "23a56c2d-795a-4439-a910-730bb6b97a3c")))))
    (file-systems (cons* (file-system
                           (mount-point "/boot/efi")
                           (device (uuid "6ED2-12E9" 'fat16))
                           (type "vfat"))
                         (file-system
                           (mount-point "/")
                           (device (uuid
                                    "5f9bfdce-0ccc-4f75-b4b9-e67a67244420"
                                    'ext4))
                           (type "ext4"))
                         %base-file-systems))))

(nonguix-guix-setup netwise)
