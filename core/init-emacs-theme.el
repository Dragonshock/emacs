;;; -*- lexical-binding: t -*-
;; [modus-themes] Fork of protesilaos/modus-themes with personal tweaks.
(use-package modus-themes
  :straight (:host github :repo "Dragonshock/modus-themes")
  :demand t)

;; [modus-themes] Trial overrides.  Add (KEY VALUE) pairs here; VALUE is
;; a color string or another named color.  Move settled pairs into the
;; fork's palettes and remove them here.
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

(defcustom +theme 'modus-operandi
  "The fixed theme used by both GUI and TUI frames."
  :type 'symbol
  :group 'faces)

(add-hook! tty-setup-hook :unless-daemonp-call-immediately
  (defun +load-theme (&optional theme)
    "Load THEME, or the fixed default theme.  GUI and TUI both use it."
    (setq theme (or theme +theme))
    (unless (member theme custom-enabled-themes)
      (mapc #'disable-theme custom-enabled-themes)
      (load-theme theme t))))

(add-hook! after-make-frame-functions
  (defun +load-theme-for-frame (frame)
    "Ensure the fixed default theme on every newly created FRAME."
    (with-selected-frame frame
      (+load-theme))))

(provide 'init-emacs-theme)
