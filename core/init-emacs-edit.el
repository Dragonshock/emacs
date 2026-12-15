;;; -*- lexical-binding: t -*-

;; [kill-ring]
(setq
 ;; Do not add the duplicates that the same as the last one to kill-ring
 kill-do-not-save-duplicates t
 ;; Save clipboard contents into kill-ring before replace them
 save-interprogram-paste-before-kill t)

(kill-ring-deindent-mode)

;; Make script file executable with `chmod +x' after save
(add-hook! after-save-hook #'executable-make-buffer-file-executable-if-script-p)

;; [autorevert]
(use-package autorevert
  :hook (find-file . +auto-revert-mode)
  :config
  (setq auto-revert-verbose t
        auto-revert-use-notify nil
        auto-revert-stop-on-user-input nil
        ;; Only prompts for confirmation when buffer is unsaved.
        revert-without-query (list "."))

  (defun +auto-revert-buffer-h (&rest _)
    "Auto revert current buffer when it is stale."
    (unless (or (active-minibuffer-window)
                (and (not auto-revert-remote-files)
                     buffer-file-name
                     (file-remote-p buffer-file-name)))
      (let ((auto-revert-mode t))
        (auto-revert-handler))))

  (defun +auto-revert-window-buffer-h (frame-or-window &rest _)
    "Auto revert buffer(s) affected by `window-buffer-change-functions'.
Global `window-buffer-change-functions' receives a frame; buffer-local hooks
receive a window."
    (cond
     ((window-live-p frame-or-window)
      (with-current-buffer (window-buffer frame-or-window)
        (+auto-revert-buffer-h)))
     ((frame-live-p frame-or-window)
      (dolist (win (window-list frame-or-window 'no-minibuf))
        (with-current-buffer (window-buffer win)
          (+auto-revert-buffer-h))))))

  (defun +auto-revert-selected-window-h (&optional frame)
    "Auto revert the selected window's buffer in FRAME."
    (let ((win (frame-selected-window (or frame (selected-frame)))))
      (when (window-live-p win)
        (with-current-buffer (window-buffer win)
          (+auto-revert-buffer-h)))))

  (defun +auto-revert-visible-buffers-h (&rest _)
    "Auto revert visible stale buffers."
    (dolist (buffer (delete-dups (mapcar #'window-buffer (window-list-1 nil 'no-minibuf t))))
      (with-current-buffer buffer
        (+auto-revert-buffer-h))))

  (defun +auto-revert-after-focus-h (&rest _)
    "Auto revert visible stale buffers when any frame gains focus."
    (when (seq-some #'frame-focus-state (frame-list))
      (+auto-revert-visible-buffers-h)))

  (define-minor-mode +auto-revert-mode
    "A lazy alternative to `global-auto-revert-mode'."
    :global t
    :group 'editing
    (when global-auto-revert-mode
      (setq +auto-revert-mode nil))
    (when +auto-revert-mode
      (remove-hook 'find-file-hook #'+auto-revert-mode))
    (let ((fn (if +auto-revert-mode #'add-hook #'remove-hook)))
      (funcall fn 'window-buffer-change-functions #'+auto-revert-window-buffer-h)
      (funcall fn 'window-selection-change-functions #'+auto-revert-selected-window-h)
      (funcall fn 'after-save-hook #'+auto-revert-visible-buffers-h)
      (funcall fn 'server-switch-hook #'+auto-revert-buffer-h))
    ;; `after-focus-change-function' replaces the obsolete `focus-in-hook'
    ;; (obsolete since Emacs 27.1).  It is a function variable, not a hook, so
    ;; it cannot go through add-hook/remove-hook above; this pair adds and
    ;; removes our function on the same terms, keeping whichever function was
    ;; there before.
    (if +auto-revert-mode
        (add-function :after after-focus-change-function
                      #'+auto-revert-after-focus-h)
      (remove-function after-focus-change-function
                       #'+auto-revert-after-focus-h))))

;; [trailing-whitespace] Built-in in Emacs 31.1 (replaces ws-butler)
(add-hook 'prog-mode-hook #'delete-trailing-whitespace-mode)

;; [editorconfig] Respect project-local formatting rules
(use-package editorconfig
  :init
  (defun +editorconfig-enable-once (&rest _)
    (when vc-handled-backends
      (advice-remove #'find-file-noselect #'+editorconfig-enable-once)
      (unless (bound-and-true-p editorconfig-mode)
        (editorconfig-mode 1))))
  (advice-add #'find-file-noselect :before #'+editorconfig-enable-once)
  (run-with-idle-timer 1.5 nil
                       (lambda ()
                         (unless (bound-and-true-p editorconfig-mode)
                           (editorconfig-mode 1)))))

;; [apheleia] Format buffers asynchronously without moving point
(use-package apheleia
  :straight t
  :commands (apheleia-format-buffer)
  :bind (("C-c c f" . apheleia-format-buffer))
  :hook (after-init . apheleia-global-mode)
  :config
  (setq apheleia-hide-log-buffers t))

;; [ispell] Spell-checker backend
(use-package ispell
  :hook ((org-mode . +ispell-org-skip-regions-h)
         ((markdown-mode markdown-ts-mode) . +ispell-markdown-skip-regions-h))
  :config
  (defun +ispell-org-skip-regions-h ()
    "Exclude Org blocks and inline markup from spell checking."
    (make-local-variable 'ispell-skip-region-alist)
    (dolist (pair '((org-property-drawer-re)
                    ("~" "~") ("=" "=")
                    ("^#\\+BEGIN_SRC" "^#\\+END_SRC")
                    ("\\\\(" "\\\\)") ("\\\\\\[" "\\\\\\]")
                    ("^\\\\begin{[^}]+}" "^\\\\end{[^}]+}")))
      (add-to-list 'ispell-skip-region-alist pair)))

  (defun +ispell-markdown-skip-regions-h ()
    "Exclude Markdown code and inline markup from spell checking."
    (make-local-variable 'ispell-skip-region-alist)
    (dolist (pair '(("`" "`")
                    ("^```" "^```")
                    ("{{" "}}")
                    ("\\\\(" "\\\\)") ("\\\\\\[" "\\\\\\]")
                    ("^\\\\begin{[^}]+}" "^\\\\end{[^}]+}")))
      (add-to-list 'ispell-skip-region-alist pair)))

  (+setopt! ispell-program-name "aspell")
  (setq ispell-dictionary "en_US"
        ispell-personal-dictionary (no-littering-expand-var-file-name "ispell/.pws"))
  (make-directory (file-name-directory ispell-personal-dictionary) t))

;; [flyspell] Spell-checking overlays for writing modes
(use-package flyspell
  :preface
  (defvar +flyspell-aspell-available 'unchecked
    "Cached result of `(executable-find \"aspell\")'.")
  (defun +flyspell-mode-maybe ()
    "Enable `flyspell-mode' only when `aspell' is available."
    (when (eq +flyspell-aspell-available 'unchecked)
      (setq +flyspell-aspell-available (not (null (executable-find "aspell")))))
    (when +flyspell-aspell-available
      (flyspell-mode 1)))
  :hook ((org-mode markdown-mode markdown-ts-mode typst-ts-mode
                   tex-mode TeX-mode) . +flyspell-mode-maybe)
  :bind (:map flyspell-mode-map
              ("C-c s ]" . flyspell-goto-next-error)
              ("C-c s [" . +flyspell-goto-previous-error)
              ("C-c s s" . flyspell-auto-correct-word)
              ("C-;" . nil)
              ("C-," . nil)
              ("C-." . nil))
  :config
  (defun +flyspell-goto-previous-error ()
    "Go to the previous Flyspell error."
    (interactive)
    (flyspell-goto-next-error t))

  (+setopt! flyspell-use-meta-tab nil)
  (setq flyspell-issue-message-flag nil
        flyspell-issue-welcome-flag nil
        flyspell-delay-use-timer t))

;; [ediff] Diff & patch
(use-package ediff
  :hook (ediff-before-setup . +ediff-save-window-config)
  :config
  ;; unfold outlines when using ediff
  (with-eval-after-load 'outline
    (add-hook! ediff-prepare-buffer-hook #'outline-show-all))

  ;; Restore window config after quitting ediff (run after `ediff-cleanup-mess').
  (defvar +ediff-saved-window-config nil)
  (defun +ediff-save-window-config ()
    (setq +ediff-saved-window-config (current-window-configuration)))
  (defun +ediff-restore-window-config ()
    (when (window-configuration-p +ediff-saved-window-config)
      (set-window-configuration +ediff-saved-window-config)))
  (add-hook! (ediff-quit-hook ediff-suspend-hook) :depth 90 #'+ediff-restore-window-config)

  (setq ediff-window-setup-function 'ediff-setup-windows-plain
        ediff-split-window-function 'split-window-horizontally
        ediff-merge-split-window-function 'split-window-horizontally)
  ;; turn off whitespace checking
  (+setopt! ediff-diff-options "-w"))

;; [elec-pair] Automatic parenthesis pairing
(use-package elec-pair
  :hook ((prog-mode conf-mode yaml-ts-mode org-mode markdown-ts-mode
                    minibuffer-mode comint-mode eshell-mode)
         . electric-pair-local-mode))

;; [line-movement] Built-in DWIM C-a / C-e (replaces mwim)
(defun +beginning-of-line-dwim (&optional arg)
  "Jump to indentation first; if already there, jump to column 0."
  (interactive "^P")
  (if arg
      (forward-line (prefix-numeric-value arg))
    (let ((col0 (line-beginning-position))
          (ind (save-excursion (back-to-indentation) (point))))
      (goto-char (if (= (point) ind) col0 ind)))))

(defun +end-of-line-dwim (&optional arg)
  "Jump before trailing whitespace first; if already there, jump to EOL."
  (interactive "^P")
  (if arg
      (forward-line (prefix-numeric-value arg))
    (let* ((eol (line-end-position))
           (eoc (save-excursion (end-of-line) (skip-chars-backward " \t") (point))))
      (goto-char (if (= (point) eoc) eol eoc)))))

(keymap-global-set "<remap> <move-beginning-of-line>" #'+beginning-of-line-dwim)
(keymap-global-set "<remap> <move-end-of-line>" #'+end-of-line-dwim)

;; [beginend] Better M-< M-> for programming
(use-package beginend
  :straight t
  :hook (after-init . beginend-global-mode)
  :config
  (beginend-define-mode telega-root-mode
    (progn
      (goto-char (max (point-min)
                      (1- telega-root-view--ewocs-marker)))
      (telega-button-forward 1 nil 'no-error))
    (progn
      (telega-button-backward 1 nil 'no-error)))

  ;; Install explicitly in case `beginend-global-mode' is already enabled.
  (add-hook! telega-root-mode-hook #'beginend-telega-root-mode))

;; Alternatives to [hungry-delete]
(setq backward-delete-char-untabify-method 'hungry)

;; [subword] Handling capitalized subwords
(use-package subword
  :hook (((prog-mode minibuffer-setup) . subword-mode)))

;; [kill-region-dwim] Emacs 31.1 built-in DWIM C-w (replaces easy-kill)
(setq kill-region-dwim 'emacs-word)

;; [root-indicator] Warn in header-line when visiting a file/dir as root (replaces sudo-edit)
(defun +warn-root-buffer-h ()
  "Show a red header-line banner when visiting a buffer as root via TRAMP."
  (when (equal (file-remote-p default-directory 'user) "root")
    (setq header-line-format
          (propertize "--- WARNING: EDITING AS ROOT! %-"
                      'face '(:background "red3" :foreground "white")))))
(add-hook! (find-file-hook dired-mode-hook) #'+warn-root-buffer-h)

;; [puni]
(use-package puni
  :straight t
  :hook ((prog-mode sgml-mode nxml-mode tex-mode eval-expression-minibuffer-setup) . puni-mode)
  :bind (:map puni-mode-map
              ("DEL" . +puni-hungry-delete))
  :config
  (defun +puni-hungry-delete ()
    (interactive)
    (if (looking-back "^[[:blank:]]+" (line-beginning-position))
        (let* ((puni-mode nil)
               (original-func (key-binding (kbd "DEL"))))
          ;; original-func is what `DEL' would be if puni-mode were disabled
          (if (eq original-func 'delete-backward-char)
              (backward-delete-char-untabify 1)
            (call-interactively original-func)))
      (puni-backward-delete-char))))

;; [dtdr-indent] Detect indentation size
(use-package dtrt-indent
  :straight t
  :preface
  (defun +dtrt-indent-mode-h ()
    "Enable `dtrt-indent-mode' in non-hidden buffers only."
    (unless (+hidden-buffer-p)
      (dtrt-indent-mode 1)))
  :hook (prog-mode . +dtrt-indent-mode-h)
  :config
  ;; Cap scan depth from default 5000 lines for faster cold file opens.
  (setq dtrt-indent-max-lines 1000))

;; [expreg]
(use-package expreg
  :straight t
  :bind (("C-=" . expreg-expand)
         ("C--" . expreg-contract)))

;; [hideshow] Code folding
(use-package hideshow
  :preface
  (defun +hideshow-setup ()
    "Set up hideshow block definitions for modes that need overrides."
    (pcase major-mode
      ('ruby-mode
       ;; `ruby-forward-sexp' has been obsolete since 28.1.  With the
       ;; default SMIE grammar it only calls `forward-sexp'.
       (setq-local hs-block-start-regexp "class\\|d\\(?:ef\\|o\\)\\|module\\|[[{]"
                   hs-block-end-regexp "end\\|[]}]"
                   hs-c-start-regexp "#\\|=begin"
                   hs-forward-sexp-function #'forward-sexp))
      ('nxml-mode
       (setq-local hs-block-start-regexp "<!--\\|<[^/>]*[^/]>"
                   hs-block-end-regexp "-->\\|</[^/>]*[^/]>"
                   hs-c-start-regexp "<!--"
                   hs-forward-sexp-function #'sgml-skip-tag-forward))
      ((or 'latex-mode 'LaTeX-mode)
       (setq-local hs-block-start-regexp "\\\\begin{[a-zA-Z*]+}\\(\\)"
                   hs-block-start-mdata-select 1
                   hs-block-end-regexp "\\\\end{[a-zA-Z*]+}"
                   hs-c-start-regexp "%"
                   hs-forward-sexp-function
                   (lambda (_arg)
                     ;; LaTeX-find-matching-end needs to be inside the environment.
                     (unless (save-excursion
                               (search-backward "\\begin{document}"
                                                (line-beginning-position) t))
                       (LaTeX-find-matching-end)))))))
  :hook (((prog-mode conf-mode yaml-ts-mode) . hs-minor-mode)
         ((ruby-mode nxml-mode latex-mode LaTeX-mode) . +hideshow-setup)
         (yaml-ts-mode . hs-indentation-mode))
  :bind (("C-c TAB" . hs-cycle)
         ("C-c `" . hs-toggle-all))
  :config
  (setq hs-indicator-type nil
        hs-display-lines-hidden t))

;; [vundo] Undo tree
(use-package vundo
  :straight t
  :config
  (setq vundo-compact-display t
        vundo-roll-back-on-quit t))

;; [undohist] Persist undo history
(use-package undo-fu-session
  :straight t
  :init
  (defun +undo-fu-session-enable-once (&rest _)
    (when (or vc-handled-backends (null buffer-file-name))
      (advice-remove #'after-find-file #'+undo-fu-session-enable-once)
      (unless (bound-and-true-p undo-fu-session-global-mode)
        (undo-fu-session-global-mode 1))))
  (advice-add #'after-find-file :before #'+undo-fu-session-enable-once)
  (run-with-idle-timer 1.5 nil
                       (lambda ()
                         (unless (bound-and-true-p undo-fu-session-global-mode)
                           (undo-fu-session-global-mode 1))))
  :config
  (setq undo-fu-session-incompatible-files '("\\.gpg$" "/COMMIT_EDITMSG\\'" "/git-rebase-todo\\'"))

  (when (executable-find "zstd")
    ;; There are other algorithms available, but zstd is the fastest
    (setq undo-fu-session-compression 'zst)))

;; [undo-hl] Highlight undo changes
(use-package undo-hl
  :straight (:host github :repo "casouri/undo-hl")
  :hook (((prog-mode text-mode conf-mode) . undo-hl-mode)))

;; [re-builder]
(use-package re-builder
  :bind (:map reb-mode-map
              ("C-c C-k" . reb-quit)
              ("C-c C-p" . reb-prev-match)
              ("C-c C-n" . reb-next-match))
  :config
  (setq reb-re-syntax 'string))

;; [separedit]
(use-package separedit
  :straight t
  :bind (:map prog-mode-map
              ("C-c '" . separedit))
  :config
  (setq separedit-default-mode 'markdown-ts-mode))

;; [substitute] Replace targets across the buffer
;; Upstream's generated autoload omits the `'keymap' type argument, so under
;; `use-package-always-defer t' binding `C-c r' would make it a non-prefix key
;; and break any later sub-key under `C-c r'.  Declaring the keymap autoload
;; here keeps `substitute' deferred while ensuring `C-c r' is a valid prefix.
(use-package substitute
  :straight t
  :init
  (autoload 'substitute-prefix-map "substitute" nil t 'keymap)
  :bind ("C-c r" . substitute-prefix-map)
  ;; NOTE: Upstream code/doc mismatch: the defcustom and README document
  ;; `substitute-post-replace-functions', but substitute.el actually runs the
  ;; undocumented `substitute-post-replace-hook'.  This :hook deliberately
  ;; relies on that bug; switching to `-functions' would break reporting
  ;; today.  Follow up when upstream fixes the inconsistency.
  :hook (substitute-post-replace . substitute-report-operation)
  :config
  (+setopt! substitute-highlight t)
  (setq substitute-fixed-letter-case nil))

;; [goto-chg] Jump to the last change
(use-package goto-chg
  :straight t
  :bind (("C-(" . goto-last-change)
         ("C-)" . goto-last-change-reverse)))

(provide 'init-emacs-edit)
