;;; fragwise: gaming desktop. Core Ultra 285K, RTX 5080, GNOME on Wayland.
;;; guix system -L linux/guix reconfigure linux/guix/fragwise.guix.scm
;;;
;;; Partition labels expected: "root" (ext4), "EFI" (vfat), "swap".

(use-modules (gnu)
             (gnu packages games)
             (gnu packages gnome)
             (gnu packages vulkan)
             (gnu packages gl)
             (gnu packages video)
             (gnu packages package-management)
             (nongnu packages chrome)
             (nongnu packages game-client)
             (nongnu packages nvidia)
             (nonguix transformations)
             (slackwise packages discord)
             (slackwise packages kernel)
             (slackwise packages tuning)
             (slackwise packages vscode)
             (slackwise system core))
(use-service-modules desktop xorg)

;; Wayland/GNOME stack rebuilt for the CPU (dependents get rebuilt too).
(define tune-desktop
  (tune-packages '("mutter" "gnome-shell" "gtk" "libinput" "pipewire"
                   "xorg-server-xwayland" "wayland")))

(define fragwise
  (operating-system
    (inherit %core-operating-system)
    (host-name "fragwise")

    (kernel-arguments
     (append '("quiet" "nvidia_drm.fbdev=1")
             %default-kernel-arguments))

    (packages
     (append (list
              ;; Gaming; Steam container bundles the NVIDIA driver.
              ;; Proton itself: scripts/proton-cachyos.sh
              steam-nvidia
              (tune-package gamemode) (tune-package mangohud)
              vulkan-tools libva-utils
              ;; Proprietary apps: Chrome from nonguix, the rest are our own
              ;; repackaged .debs (linux/guix-packages/scripts/deb2guix.py).
              google-chrome-stable
              discord
              vscode)
             %core-packages
             %base-packages))

    (services
     (append (list (service gnome-desktop-service-type
                            (gnome-desktop-configuration
                             (gnome (tune-desktop gnome))))
                   (udev-rules-service 'steam-devices steam-devices-udev-rules))
             %core-services
             (modify-services %desktop-services
               (gdm-service-type config =>
                                 (gdm-configuration
                                  (inherit config)
                                  (wayland? #t))))))

    (bootloader (bootloader-configuration
                 (bootloader grub-efi-bootloader)
                 (targets (list "/boot/efi"))
                 (keyboard-layout (keyboard-layout "us"))))
    (swap-devices (list (swap-space (target (file-system-label "swap")))))
    (file-systems (cons* (file-system
                           (mount-point "/boot/efi")
                           (device (file-system-label "EFI"))
                           (type "vfat"))
                         (file-system
                           (mount-point "/")
                           (device (file-system-label "root"))
                           (type "ext4"))
                         %base-file-systems))))

;; Compose: nonguix substitutes/channel, CachyOS-BORE kernel + blobs + microcode,
;; and the NVIDIA driver (open kernel modules are required on Blackwell).
((compose nonguix-guix-setup
          (nonguix-transformation-linux #:linux linux-cachyos)
          (nonguix-transformation-nvidia #:open-source-kernel-module? #t))
 fragwise)
