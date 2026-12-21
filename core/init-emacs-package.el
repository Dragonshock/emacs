;;; -*- lexical-binding: t -*-

(require 'package)

(add-to-list 'package-archives
             '("melpa" . "https://melpa.org/packages/") t)

;; `package-enable-at-startup' is t by default, so Emacs has normally
;; initialized package.el before loading this file; redo it only when
;; something disabled that.
(unless (bound-and-true-p package--initialized)
  (package-initialize))

(setopt use-package-always-ensure t
        use-package-always-defer t
        use-package-expand-minimally t
        use-package-enable-imenu-support t
        package-native-compile t
        package-vc-allow-build-commands '(liberime emureader omd))

(provide 'init-emacs-package)
