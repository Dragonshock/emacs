;;; -*- lexical-binding: t -*-

;; [modus-themes] Trial overrides.  Add (KEY VALUE) pairs here; VALUE is
;; a color string or another named color.  Move settled pairs into a
;; derivative theme and remove them here.
(setq modus-themes-common-palette-overrides
      '((number fg-link)))

;; Per-variant examples (uncomment to use):
;; (setq modus-operandi-palette-overrides '((bg-main "#fafafa")))
;; (setq modus-vivendi-palette-overrides '((bg-main "#0d0e1c")))

;; Style options:
(setq modus-themes-italic-constructs t)
(setq modus-themes-bold-constructs t)
;; (setq modus-themes-mixed-fonts t)
;; (setq modus-themes-variable-pitch-ui t)

(defcustom +gui-theme 'modus-operandi
  "Theme applied to GUI frames by `+load-theme'."
  :type 'symbol :group 'faces)

(defcustom +tty-theme 'modus-vivendi
  "Theme applied to TTY frames by `+load-theme'."
  :type 'symbol :group 'faces)

(defun +load-theme (&optional frame)
  "Enable the built-in Modus theme that suits FRAME's display type.
GUI frames get `+gui-theme', TTY frames `+tty-theme'.  Any other enabled
theme is disabled; the target theme is only loaded when not already on."
  (interactive)
  (let* ((frame (or frame (selected-frame)))
         (theme (if (display-graphic-p frame) +gui-theme +tty-theme)))
    (mapc #'disable-theme
          (delq theme (copy-sequence custom-enabled-themes)))
    (unless (memq theme custom-enabled-themes)
      (load-theme theme t))))

(add-hook 'after-make-frame-functions #'+load-theme)
(unless (daemonp)
  (funcall #'+load-theme))

(provide 'init-emacs-theme)
