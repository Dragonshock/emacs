;;; -*- lexical-binding: t -*-

(require 'package)

(add-to-list 'package-archives
             '("melpa" . "https://melpa.org/packages/") t)

;; Keep Custom out of init.el: `use-package :vc' and `org' faces otherwise
;; append `custom-set-variables'/`custom-set-faces' to the tangle output.
;; Loading this file explicitly also makes saved `package-vc-selected-packages'
;; available before any `:vc' declaration runs.
(setq custom-file (expand-file-name "var/custom.el" user-emacs-directory))
(make-directory (file-name-directory custom-file) t)
(when (file-exists-p custom-file)
  (load custom-file nil 'nomessage))

;; `package-enable-at-startup' is t by default, so Emacs has normally
;; initialized package.el before loading this file; redo it only when
;; something disabled that.
(unless (bound-and-true-p package--initialized)
  (package-initialize))

(defun +package-vc-register (spec)
  "Put SPEC at the front of `package-vc-selected-packages'.
`package-vc--desc->spec' prefers the archive specification when a package
also exists on MELPA/GNU ELPA, which silently drops build keywords such as
`:make' or `:shell-command'.  Registering the full specification here makes
the build step survive for packages that need it."
  (setq package-vc-selected-packages
        (cons spec
              (assq-delete-all (car spec)
                               (bound-and-true-p package-vc-selected-packages)))))

(setopt use-package-always-ensure t
        use-package-always-defer t
        use-package-expand-minimally t
        use-package-enable-imenu-support t
        package-native-compile t
        package-vc-allow-build-commands '(liberime emureader omd))

(provide 'init-emacs-package)
