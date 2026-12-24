;; Install with: cp channels.scm ~/.config/guix/channels.scm && guix pull
;; (also used by `guix time-machine -C channels.scm -- ...`).
(cons* (channel
        (name 'slackwise)
        (url "https://github.com/Slackwise/slackwise-guix-channel")
        (branch "dev"))
       (channel
        (name 'nonguix)
        (url "https://gitlab.com/nonguix/nonguix")
        (introduction
         (make-channel-introduction
          "897c1a470da759236cc11798f4e0a5f7d4d59fbc"
          (openpgp-fingerprint
           "2A39 3FFF 68F4 EF7A 3D29  12AF 6F51 20A0 22FB B2D5"))))
       %default-channels)
