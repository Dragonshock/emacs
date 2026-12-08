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

(defcustom +gui-theme 'modus-operandi
  "Theme applied to GUI frames when `+theme' is `modus-dual'."
  :type 'symbol :group 'faces)

(defcustom +tty-theme 'modus-vivendi
  "Theme applied to TTY frames when `+theme' is `modus-dual'."
  :type 'symbol :group 'faces)

(defcustom +theme 'modus-dual
  "Default theme (`modus-dual' pairs `+gui-theme' on GUI with `+tty-theme' on TTY)."
  :type 'symbol :group 'faces)

(defun +modus-dual--tag (spec type)
  "Gate face SPEC clauses to TYPE (`graphic' or `tty'), folding `default'."
  (let (defs out uncond)
    (dolist (e spec)
      (let* ((d (car e)) (r (cdr e))
             (a (if (and (consp (car r)) (null (cdr r))) (car r) r))
             (req (and (listp d) (assq 'type d))))
        (cond ((eq d 'default) (setq defs (append defs a)))
              ((or (eq d t) (null d)) (setq uncond t)
               (push (cons `((type ,type)) (append defs a)) out))
              ((and (listp d) (or (null req) (memq type (cdr req))))
               (push (cons (if req d (cons `(type ,type) d)) (append defs a)) out)))))
    (nreverse (if (and defs (not uncond)) (cons (cons `((type ,type)) defs) out) out))))

(defun +modus-dual--build ()
  "Build in-memory `modus-dual' from `+gui-theme' and `+tty-theme'."
  (let ((faces (make-hash-table :test 'eq)) vars merged (custom--inhibit-theme-enable t))
    (dolist (p `((,+gui-theme . graphic) (,+tty-theme . tty)))
      (load-theme (car p) t t)
      (put 'modus-dual (cdr p) nil)
      (dolist (s (get (car p) 'theme-settings))
        (pcase s
          (`(theme-face ,f ,_ ,spec)
           (puthash f (nconc (gethash f faces) (+modus-dual--tag spec (cdr p))) faces))
          (`(theme-value frame-background-mode ,_ ,val) (put 'modus-dual (cdr p) (eval val t)))
          (`(theme-value ,v ,_ ,val)
           (when (and (eq (cdr p) 'graphic) (not (eq v 'hl-todo-keyword-faces)))
             (push (list v val) vars))))))
    (put 'modus-dual 'theme-settings nil)
    (custom-declare-theme 'modus-dual 'modus-dual-theme "Dual GUI/TTY Modus theme."
                          '(:kind color-scheme :family modus-themes))
    (maphash (lambda (f spec) (push (list f spec) merged)) faces)
    (apply #'custom-theme-set-faces 'modus-dual merged)
    (when vars (apply #'custom-theme-set-variables 'modus-dual (nreverse vars)))
    (provide-theme 'modus-dual)))

(defun +modus-dual--sync-bg (&optional frame keep-face-specs)
  "Sync FRAME's `background-mode' for `modus-dual' (resistant to OSC 11).
Clears global `frame-background-mode' when syncing so terminal OSC 11 or
manual overrides cannot invert the dual theme.  When KEEP-FACE-SPECS is
non-nil (during `tty-setup-hook'), skip eager face recalculation because
`face-set-after-frame-default' runs right after."
  (let* ((f (or frame (selected-frame)))
         (gui (display-graphic-p f))
         (mode (or (get 'modus-dual (if gui 'graphic 'tty)) (if gui 'light 'dark))))
    (unless (and (null frame-background-mode)
                 (eq (terminal-parameter f 'background-mode) mode)
                 (eq (frame-parameter f 'background-mode) mode))
      (setq frame-background-mode nil)
      (set-terminal-parameter f 'background-mode mode)
      (frame-set-background-mode f keep-face-specs))))

(add-hook! enable-theme-functions :depth -50
  (defun +modus-dual--on-enable (theme)
    (when (eq theme 'modus-dual) (mapc #'+modus-dual--sync-bg (frame-list)))))

(defun +load-theme (&optional theme rebuild)
  "Load THEME (default `+theme').  Rebuild `modus-dual' when REBUILD is non-nil."
  (interactive)
  (setq theme (or theme +theme))
  (cond
   ((eq theme 'modus-dual)
    (let ((build (or rebuild (not (get 'modus-dual 'theme-settings)))))
      (if (or build (not (memq 'modus-dual custom-enabled-themes)))
          (progn (mapc #'disable-theme custom-enabled-themes)
                 (when build (+modus-dual--build))
                 (enable-theme 'modus-dual))
        (+modus-dual--sync-bg (selected-frame)))))
   ((not (memq theme custom-enabled-themes))
    (mapc #'disable-theme custom-enabled-themes)
    (load-theme theme t))))

(defun +reload-dual-modus-theme ()
  "Rebuild and re-enable `modus-dual' (e.g., after editing palette overrides)."
  (interactive)
  (+load-theme 'modus-dual t))

(defun +load-theme-for-tty ()
  "Pre-set `background-mode' on TTY frames during `tty-setup-hook' before face defaults run."
  (cond ((null custom-enabled-themes) (+load-theme))
        ((memq 'modus-dual custom-enabled-themes)
         (dolist (f (frame-list))
           (unless (display-graphic-p f)
             (+modus-dual--sync-bg f t))))))

(defun +load-theme-for-frame (&optional frame)
  "Ensure default theme on startup and sync `modus-dual' `background-mode'."
  (with-selected-frame (or frame (selected-frame))
    (cond ((null custom-enabled-themes) (+load-theme))
          ((memq 'modus-dual custom-enabled-themes) (+modus-dual--sync-bg)))))

(add-hook! tty-setup-hook :depth 90 #'+load-theme-for-tty)
(add-hook! after-make-frame-functions :unless-daemonp-call-immediately #'+load-theme-for-frame)

(provide 'init-emacs-theme)
