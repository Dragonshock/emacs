;;; -*- lexical-binding: t -*-

;;; Minibuffer

(use-package vertico
  ;; MELPA's recipe already ships extensions/vertico-*.el; a custom :files
  ;; here made straight warn about two different recipes for the package.
  :straight t
  :bind (:map vertico-map
              ("TAB" . minibuffer-complete)
              ("<tab>" . minibuffer-complete)
              ("C-<return>" . vertico-exit-input))
  :hook ((after-init . vertico-mode))
  :config
  (setq vertico-cycle t
        vertico-count 15))

(use-package vertico-directory
  :after vertico
  :bind (:map vertico-map
              ("RET" . vertico-directory-enter)
              ("DEL" . vertico-directory-delete-char)
              ("M-DEL" . vertico-directory-delete-word)))

(use-package vertico-quick
  :after vertico
  :bind (:map vertico-map
              ("C-," . vertico-quick-jump)))

(use-package vertico-buffer
  :after vertico
  :hook (vertico-mode . vertico-buffer-mode)
  :config
  (setq vertico-buffer-display-action '(display-buffer-in-direction
                                        (direction . below)
                                        (window-height . 0.5)))
  (defun +vertico-buffer-disable-mode-line ()
    (mode-line-invisible-mode))
  (advice-add 'vertico-buffer--setup :before #'+vertico-buffer-disable-mode-line))

;;; Matching styles

(use-package orderless
  :straight t
  :init
  ;; Keep `orderless-affix-dispatch' so a modifier works as a prefix or a
  ;; suffix.  `@' marks annotations here; orderless uses `&' for that.
  (setq orderless-affix-dispatch-alist
        '((?% . char-fold-to-regexp)
          (?! . orderless-not)
          (?@ . orderless-annotation)
          (?, . orderless-initialism)
          (?= . orderless-literal)
          (?^ . orderless-literal-prefix)
          (?~ . orderless-flex)))

  (defun +orderless-consult-dollar (pattern _index _total)
    "Let a trailing $ match before Consult's disambiguation suffix."
    (when (and (not (string-empty-p pattern)) (string-suffix-p "$" pattern))
      `(orderless-regexp . ,(concat (substring pattern 0 -1) "[\x200000-\x300000]*$"))))

  (setq completion-styles '(orderless basic)
        completion-category-defaults nil
        completion-ignore-case t
        completion-category-overrides '((file (styles basic partial-completion))
                                        (eglot (styles orderless))
                                        (eglot-capf (styles orderless)))
        orderless-style-dispatchers '(orderless-affix-dispatch +orderless-consult-dollar)
        orderless-component-separator #'orderless-escapable-split
        completions-sort 'historical
        completion-pcm-leading-wildcard t))

(use-package marginalia
  :straight t
  :hook (vertico-mode . marginalia-mode))

;;; Actions and search commands

(use-package embark
  :straight t
  :bind (("C-;" . embark-act)
         ("M-;" . embark-dwim)
         ("C-h E" . embark-bindings)
         :map embark-file-map
         ("s" . +find-file-with-sudo)
         ("g" . +embark-magit-status)
         ;; Collect/export only inside the minibuffer, as Prot does: a
         ;; global C-c C-c would be shadowed by org-ctrl-c-ctrl-c and
         ;; comment-dwim in their major modes.
         :map minibuffer-local-map
         ("C-c C-c" . embark-collect)
         ("C-c C-e" . embark-export))
  :init
  (setq prefix-help-command 'embark-prefix-help-command)
  :config
  (add-to-list 'display-buffer-alist
               '("\\`\\*Embark Collect \\(Live\\|Completions\\)\\*"
                 nil
                 (window-parameters (mode-line-format . none))))

  (defun +find-file-with-sudo (file)
    "Visit FILE with root privileges via TRAMP."
    (interactive "FVisit file as root: ")
    (find-file (concat "/sudo::" (expand-file-name file))))

  (defun +embark-magit-status (file)
    "Run `magit-status` on repo containing the embark target."
    (interactive "GFile: ")
    (magit-status (locate-dominating-file file ".git"))))

(use-package embark-consult
  :straight t
  :after (embark consult))

(use-package consult
  :straight t
  :bind (([remap bookmark-jump]                 . consult-bookmark)
         ([remap list-registers]                . consult-register)
         ([remap goto-line]                     . consult-goto-line)
         ([remap imenu]                         . consult-imenu)
         ("M-s M-i"                             . consult-imenu)
         ("M-s M-I"                             . consult-imenu-multi)
         ([remap locate]                        . consult-locate)
         ([remap load-theme]                    . consult-theme)
         ([remap man]                           . consult-man)
         ([remap recentf-open-files]            . consult-recent-file)
         ([remap switch-to-buffer]              . consult-buffer)
         ([remap switch-to-buffer-other-window] . consult-buffer-other-window)
         ([remap switch-to-buffer-other-frame]  . consult-buffer-other-frame)
         ([remap yank-pop]                      . consult-yank-pop)
         ("M-s M-l"                             . consult-line)
         ("M-s M-g"                             . consult-ripgrep)
         ("M-s M-f"                             . consult-fd)
         :map minibuffer-mode-map
         ("C-r"                                 . consult-history))
  :init
  ;; [consult-register] Configure the register preview window.
  ;; This adds thin lines, sorting and hides the mode line of the window.
  (advice-add #'register-preview :override #'consult-register-window)
  (setq register-preview-delay 0.5)

  ;; [consult-xref] Use Consult to select xref locations with preview.
  (setq xref-show-xrefs-function #'consult-xref
        xref-show-definitions-function #'consult-xref)
  :config
  (setq consult-narrow-key "<"
        consult-async-min-input 1
        consult-async-refresh-delay 0.05)

  ;; better preview
  (consult-customize
   consult-ripgrep consult-git-grep consult-grep
   consult-bookmark consult-recent-file
   consult-buffer
   :preview-key "C-M-p")
  (consult-customize
   consult-theme
   :preview-key (list "C-M-p" :debounce 0.6 'any))

  ;; `consult-theme' 会为每个候选加载一次做预览；TUI/256 色帧下每次加载都
  ;; 很贵，故只保留整个 modus 家族（正则串匹配）。
  (setq consult-themes '("\\`modus-"))

  (defun +consult--fd-async (sink)
    "Build a `consult--process-collection' pipeline for the current directory."
    (let ((dir (or (consult--project-root)
                   (expand-file-name default-directory)))
          (consult-fd-args '("fd" "--full-path" "--color=never" "--hidden" "--follow"
                             "--exclude=.git" "--max-results=100")))
      (funcall (consult--process-collection
                   (consult--fd-make-builder (list dir))
                 :transform (consult--async-map #'abbreviate-file-name)
                 :highlight t
                 :file-handler t)
               sink)))

  (defvar +consult-source-fd
    (list :name     "Find"
          :narrow   ?d
          :category 'file
          :face     'consult-file
          :history  'file-name-history
          :state    #'consult--file-state
          ;; Defer pipeline construction until each `consult-buffer' call so
          ;; the project root / `default-directory' is resolved dynamically.
          :async    #'+consult--fd-async))
  (add-to-list 'consult-buffer-sources '+consult-source-fd 'append))

;; [consult-dir] Insert path quickly in minibuffer
(use-package consult-dir
  :straight t
  :after vertico
  :bind (([remap list-directory] . consult-dir)
         :map vertico-map
         ("C-x C-d" . consult-dir)
         ("C-x C-j" . consult-dir-jump-file))
  :config
  (add-to-list 'consult-dir-sources 'consult-dir--source-tramp-ssh t)
  (add-to-list 'consult-dir-sources 'consult-dir--source-tramp-local t))

;;; In-buffer completion

(use-package corfu
  ;; MELPA's recipe already ships extensions/corfu-*.el, which covers
  ;; corfu-history, corfu-popupinfo and corfu-quick.  A custom :files here
  ;; made straight warn about two different recipes for the same package.
  :straight t
  :preface
  (defun +corfu-enable-in-minibuffer ()
    "Enable Corfu in the minibuffer if `completion-at-point' is bound."
    (when (where-is-internal #'completion-at-point (list (current-local-map)))
      (corfu-mode 1)))
  :hook (((prog-mode conf-mode shell-mode eshell-mode text-mode
                     agent-shell-mode agent-shell-viewport-edit-mode) . corfu-mode)
         ((eshell-mode shell-mode) . (lambda () (setq-local corfu-auto nil)))
         (minibuffer-setup . +corfu-enable-in-minibuffer))
  :bind (:map corfu-map
              ("TAB" . corfu-complete)
              ("<tab>" . corfu-complete)
              ("S-TAB" . +corfu-move-to-minibuffer)
              ("S-<tab>" . +corfu-move-to-minibuffer)
              ("<backtab>" . +corfu-move-to-minibuffer)
              ("RET" . nil))
  :init
  ;; Register outside `:after corfu' so `savehist-save' keeps `corfu-history'
  ;; even in sessions where Corfu was never loaded.
  (with-eval-after-load 'savehist
    (cl-pushnew 'corfu-history savehist-additional-variables))
  :config
  (setq corfu-cycle t
        ;; corfu-mode is only enabled in the modes listed in the :hook
        ;; above, so this global value never reaches a buffer whose capf
        ;; is untrusted (README: capf may run arbitrary code).
        corfu-auto t
        corfu-auto-prefix 2
        corfu-preselect 'first
        corfu-preview-current nil
        corfu-auto-delay 0.2)

  (defun +corfu-move-to-minibuffer ()
    "Use Consult's minibuffer UI for the current completion-in-region table."
    (interactive)
    (pcase completion-in-region--data
      (`(,beg ,end ,table ,pred ,extras)
       (let ((completion-extra-properties extras)
             completion-cycle-threshold completion-cycling)
         (consult-completion-in-region beg end table pred)))))
  (add-to-list 'corfu-continue-commands #'+corfu-move-to-minibuffer))

(use-package corfu-history
  :after corfu
  :demand t
  :config
  (corfu-history-mode 1))

(use-package corfu-popupinfo
  :after corfu
  :demand t
  :config
  (corfu-popupinfo-mode 1)
  (setq corfu-popupinfo-delay '(1.0 . 1.0)))

(use-package corfu-quick
  :after corfu
  :bind (:map corfu-map
              ("C-, ," . corfu-quick-complete)))

(use-package cape
  :straight t
  :hook ((TeX-mode LaTeX-mode org-mode markdown-ts-mode) . +cape-tex-setup)
  :init
  (defvar +cape-dabbrev-max-buffer-size (* 300 1024)
    "Maximum size in bytes of other buffers scanned by `cape-dabbrev'.")

  (defun +cape-dabbrev-buffers ()
    "Return same-mode buffers eligible for `cape-dabbrev'.
Excludes hidden buffers, other buffers larger than
`+cape-dabbrev-max-buffer-size', and modes listed in
`dabbrev-ignored-buffer-modes' (which `dabbrev' bypasses whenever
`dabbrev-search-these-buffers-only' is non-nil)."
    (let ((ignored (bound-and-true-p dabbrev-ignored-buffer-modes))
          (cur (current-buffer)))
      (seq-filter
       (lambda (buf)
         (and (not (+hidden-buffer-p buf))
              (or (eq buf cur)
                  (< (buffer-size buf) +cape-dabbrev-max-buffer-size))
              (not (memq (buffer-local-value 'major-mode buf) ignored))))
       (cape-same-mode-buffers))))

  (setq cape-dabbrev-buffer-function #'+cape-dabbrev-buffers)
  (setq-default completion-at-point-functions
                (append completion-at-point-functions (list #'cape-file #'cape-dabbrev)))

  (defun +cape-tex-setup ()
    (add-hook 'completion-at-point-functions #'cape-tex 90 t)))

;;; Snippets

(use-package tempel
  :straight t
  :bind (:map tempel-map
              ("TAB" . tempel-next)
              ("<tab>" . tempel-next)
              ("S-<tab>" . tempel-previous)
              ("<backtab>" . tempel-previous))
  :hook (((prog-mode text-mode conf-mode) . +tempel-setup-capf)
         ((prog-mode text-mode) . tempel-abbrev-mode))
  :init
  (defvar +tempel-trigger-capf nil)

  (defun +tempel-setup-capf ()
    (add-hook 'completion-at-point-functions
              (or +tempel-trigger-capf
                  (setq +tempel-trigger-capf (cape-capf-trigger #'tempel-complete ?/)))
              -90 t)))

(use-package tempel-collection
  :straight t
  :after tempel)

(use-package dabbrev
  :config
  (setq dabbrev-ignored-buffer-regexps '("\\.\\(?:pdf\\|jpe?g\\|png\\)\\'"))
  (dolist (mode '(telega-chat-mode telega-root-mode
                  elfeed-show-mode elfeed-search-mode
                  comint-mode agent-shell-mode
                  compilation-mode magit-status-mode
                  help-mode Info-mode))
    (add-to-list 'dabbrev-ignored-buffer-modes mode)))

(provide 'init-emacs-completion)
