;;; -*- lexical-binding: t -*-

;; [modus-themes] Palette overrides restored from the retired personal fork
;; (Dragonshock/modus-themes: 408bc5b, b96d258, 616201b).  Keys resolve
;; through the theme's own semantic palette, so both variants follow them.
(setq modus-themes-common-palette-overrides
      '((number fg-link)
        (fringe bg-main)
        (bg-line-number-inactive bg-main)
        (bg-line-number-active bg-inactive)
        (bg-mode-line-active bg-main)
        (bg-mode-line-inactive bg-dim)))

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

;; [modus-themes] Face attributes restored from the retired fork.  The
;; palette overrides above cannot express :box nil, :inherit, or :height, so
;; those live here.  `modus-themes-with-colors' binds the active theme's
;; semantic palette; `custom-theme-set-faces' stores the specs in THEME (not
;; in `custom-file') and applies them to the already enabled theme without
;; recursing through `enable-theme-functions'.
(eval-when-compile
  (require-theme 'modus-themes))
(defun +modus-themes-apply-custom-faces (theme)
  "Apply personal face attributes for the built-in Modus THEME."
  (when (memq theme '(modus-operandi modus-vivendi))
    (dolist (face '(vertical-border window-divider fill-column-indicator
                    diredfl-exec-priv flymake-end-of-line-diagnostics-face
                    flymake-error-echo-at-eol flymake-note-echo-at-eol
                    flymake-warning-echo-at-eol mode-line mode-line-active
                    mode-line-inactive mu4e-header-key-face mu4e-unread-face
                    tab-bar tab-bar-tab-inactive tab-bar-tab-ungrouped
                    telega-msg-heading telega-root-heading telega-unmuted-count))
      (unless (facep face) (make-face face)))
    (modus-themes-with-colors
      (custom-theme-set-faces
       theme
       `(vertical-border ((t (:foreground ,bg-inactive))))
       `(window-divider ((t (:foreground ,bg-inactive))))
       `(fill-column-indicator ((((type tty)) :height 1.0 :background unspecified :foreground ,bg-active)
                                (((type graphic)) :height 1 :background unspecified :foreground ,bg-active)))
       `(diredfl-exec-priv ((t (:foreground ,fg-main :inherit bold))))
       `(flymake-end-of-line-diagnostics-face ((t (:inherit modus-themes-slant :height 0.85 :underline t))))
       `(flymake-error-echo-at-eol ((t (:inherit modus-themes-slant :foreground ,err :height 0.85 :underline t))))
       `(flymake-note-echo-at-eol ((t (:inherit modus-themes-slant :foreground ,info :height 0.85 :underline t))))
       `(flymake-warning-echo-at-eol ((t (:inherit modus-themes-slant :foreground ,warning :height 0.85 :underline t))))
       ;; `custom-theme-set-faces' replaces the theme's whole spec for a face,
       ;; so repeat the base attributes (inherit/background/foreground) that
       ;; upstream's mode-line faces carry; only `:box nil' is the local change.
       `(mode-line ((t (:inherit modus-themes-ui-variable-pitch
                        :background ,bg-mode-line-active
                        :foreground ,fg-mode-line-active
                        :box nil))))
       `(mode-line-active ((t (:inherit modus-themes-ui-variable-pitch
                               :background ,bg-mode-line-active
                               :foreground ,fg-mode-line-active
                               :box nil))))
       `(mode-line-inactive ((t (:inherit modus-themes-ui-variable-pitch
                                 :background ,bg-mode-line-inactive
                                 :foreground ,fg-mode-line-inactive
                                 :box nil))))
       '(mu4e-header-key-face ((t (:inherit (diary bold)))))
       '(mu4e-unread-face ((t (:inherit shr-h4))))
       `(tab-bar ((t (:inherit modus-themes-ui-variable-pitch :background unspecified))))
       '(tab-bar-tab-inactive ((t (:inherit shadow :background unspecified :box nil))))
       '(tab-bar-tab-ungrouped ((t (:background unspecified :box nil))))
       `(telega-msg-heading ((t (:background ,bg-main))))
       `(telega-root-heading ((t (:inherit bold :background ,bg-hl-line))))
       '(telega-unmuted-count ((t (:inherit button :foreground unspecified))))))))

(add-hook 'enable-theme-functions #'+modus-themes-apply-custom-faces)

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

;; `+load-theme' skips `load-theme' when the target theme is already enabled,
;; in which case `enable-theme-functions' never runs; apply the face specs once
;; here so a reused session still gets them.
(when (fboundp '+modus-themes-apply-custom-faces)
  (dolist (theme custom-enabled-themes)
    (+modus-themes-apply-custom-faces theme)))

(provide 'init-emacs-theme)
