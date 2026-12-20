;;; -*- lexical-binding: t -*-

;; [compile]
(use-package compile
  :config
  (setq compilation-always-kill t       ; kill compilation process before starting another
        compilation-ask-about-save nil  ; save all buffers on `compile'
        compilation-scroll-output 'first-error)

  ;; Automatically truncate compilation buffers so they don't accumulate too
  ;; much data and bog down the rest of Emacs.
  (autoload 'comint-truncate-buffer "comint" nil t)
  (add-hook! compilation-filter-hook
    (defun +compilation--truncate-buffer-h (&optional _string)
      "Rate-limit `comint-truncate-buffer' in compilation buffers."
      (require 'comint)
      (when (> (buffer-size)
               (* 80 comint-buffer-maximum-size))
        (let ((gc-cons-threshold most-positive-fixnum)
              (gc-cons-percentage 1.0))
          (with-silent-modifications
            (comint-truncate-buffer))))))

  (add-hook 'compilation-filter-hook #'ansi-color-compilation-filter))

;; [comment] comment over empty lines
(setq comment-empty-lines t)

;; [xref] Cross reference
(use-package xref
  :init
  (defadvice! +xref--push-marker-stack-a (&rest _)
    :before '(find-function consult-imenu consult-ripgrep)
    (require 'xref)
    (xref-push-marker-stack (point-marker)))
  :config
  (setq
   xref-search-program 'ripgrep
   ;; TODO: https://github.com/oantolin/embark/issues/162#issuecomment-785039305
   ;; Maybe a bug?
   xref-history-storage 'xref-window-local-history))

;; [Eglot] LSP support
(use-package eglot
  :straight (:type built-in)
  :preface
  (defconst +eglot-auto-start-modes
    '(c-mode c++-mode rust-mode python-mode java-mode
             c-ts-mode c++-ts-mode rust-ts-mode python-ts-mode java-ts-mode)
    "Major modes where Eglot should start automatically.")

  (defun +eglot-ensure-h ()
    "Start Eglot in non-hidden buffers only."
    (unless (+hidden-buffer-p)
      (eglot-ensure)))
  :init
  (dolist (mode +eglot-auto-start-modes)
    (add-hook (intern (format "%s-hook" mode)) #'+eglot-ensure-h))
  :custom-face (eglot-highlight-symbol-face ((t (:underline t))))
  :bind (:map eglot-mode-map
              ("M-<return>" . eglot-code-actions)
              ("M-/" . eglot-find-typeDefinition)
              ("M-?" . xref-find-references))
  :config
  (setq eglot-events-buffer-config '(:size 0 :format full)
        eglot-extend-to-xref t
        eglot-autoshutdown t
        eglot-documentation-renderer 'markdown-ts-view-mode
        eglot-code-action-indications nil)

  ;; LSP server settings
  (setq-default eglot-workspace-configuration
                `((:pylsp . (:plugins (:jedi_completion (:fuzzy t))))
                  (:rust-analyzer . (:cargo (:allTargets t :features "all")
                                            :checkOnSave :json-false
                                            :completion (:termSearch (:enable t)
                                                                     :fullFunctionSignatures (:enable t))
                                            :hover (:memoryLayout (:size "both")
                                                                  :show (:traitAssocItems 5)
                                                                  :documentation (:keywords (:enable :json-false)))
                                            :inlayHints (:lifetimeElisionHints (:enable "skip_trivial" :useParameterNames t)
                                                                               :closureReturnTypeHints (:enable "always")
                                                                               :discriminantHints (:enable "fieldless")
                                                                               :genericParameterHints (:lifetime (:enable t)))
                                            :semanticHighlighting (:operator (:specialization (:enable t))
                                                                             :punctuation (:enable t :specialization (:enable t)))
                                            :workspace (:symbol (:search (:kind "all_symbols"
                                                                                :scope "workspace_and_dependencies")))
                                            :references (:excludeImports t
                                                                         :excludeTests t)
                                            :lru (:capacity 1024)
                                            :diagnostics (:enable :json-false)))
                  (:typescript . (:preferences (:importModuleSpecifierPreference "non-relative")))
                  (:java . (,@(when-let* ((java21 (getenv "JAVA21_HOME")))
                                `(:configuration
                                  (:runtimes [(:name "JavaSE-21" :path ,java21 :default t)])))
                            :import (:gradle (:enabled t
                                                       :wrapper (:enabled t)))
                            :autobuild (:enabled :json-false)
                            :extendedClientCapabilities (:classFileContentsSupport t)))))

  ;; Java integration
  (defun +jdtls-command-contact (&optional _interactive)
    (let* ((jdtls-java-home (getenv "JDTLS_JAVA_HOME"))
           (project-root (or (when-let* ((proj (project-current nil)))
                               (project-root proj))
                             default-directory))
           (data-dir
            (file-name-concat
             (no-littering-expand-var-file-name "lsp-cache/")
             (md5 (expand-file-name project-root)))))
      `(,@(when (and jdtls-java-home (not (string-empty-p jdtls-java-home)))
            (list "env" (concat "JAVA_HOME=" jdtls-java-home)))
        "jdtls" "--jvm-arg=-Xmx16G" "-data" ,data-dir)))
  (push '(java-mode . +jdtls-command-contact) eglot-server-programs)

  (add-to-list 'eglot-stay-out-of 'flymake-diagnostic-functions)
  (add-hook! eglot-managed-mode-hook
    (defun +eglot-managed-mode-h ()
      "Install or remove integrations as Eglot starts or stops managing."
      (if (eglot-managed-p)
          (progn
            (add-hook! flymake-diagnostic-functions :local #'eglot-flymake-backend)
            ;; We call Eldoc manually while Eglot is active.
            (setq-local eldoc-documentation-strategy 'eldoc-documentation-compose-eagerly)
            (eldoc-mode -1))
        (remove-hook 'flymake-diagnostic-functions #'eglot-flymake-backend t))
      (when flymake-mode
        (flymake-start)))))

(use-package eglot-tempel
  :straight t
  :after (eglot tempel)
  :demand t
  :config
  (eglot-tempel-mode 1))

;; [Eldoc]
(use-package eldoc
  :bind (("C-h h" . eldoc))
  :config
  (setq eldoc-echo-area-prefer-doc-buffer t
        eldoc-echo-area-use-multiline-p nil)
  (+setopt! eldoc-help-at-pt t))

;; [help]
(use-package help
  :bind (("s-?" . display-local-help)))

;; [consult-eglot] Eglot support for consult
(use-package consult-eglot
  :after consult eglot
  :straight t
  :bind (:map eglot-mode-map
              ([remap xref-find-apropos] . consult-eglot-symbols)))

;; [dape] Debug Adapter Protocol client
(use-package dape
  :straight t
  :init
  (setq dape-buffer-window-arrangement 'right)
  :config
  ;; Save file-visiting buffers before starting a debug session.
  (add-hook! dape-start-hook (save-some-buffers t t)))

;; [flymake] On-the-fly syntax checker
(use-package flymake
  :straight (:type built-in)
  :preface
  (defun +flymake-show-buffer-diagnostics-single-a (args)
    "Pass at most one diagnostic to `flymake-show-buffer-diagnostics'.
Emacs 31's interactive form returns every diagnostic at point as a
separate argument, although the command accepts only one."
    (if (cdr args) (list (car args)) args))

  (defun +flymake-mode-h ()
    "Enable Flymake with local shared backends in non-hidden buffers."
    (unless (+hidden-buffer-p)
      ;; Eglot will supply diagnostics for these modes.  Remove their native
      ;; backends before enabling Flymake so an asynchronous checker cannot
      ;; report after Eglot has taken over (notably `rust-ts-flymake').
      (when (memq major-mode +eglot-auto-start-modes)
        (dolist (backend '(rust-ts-flymake flymake-cc python-flymake))
          (remove-hook 'flymake-diagnostic-functions backend t)))
      (add-hook 'flymake-diagnostic-functions #'hl-todo-flymake nil t)
      (flymake-mode 1)))
  :hook ((prog-mode . +flymake-mode-h))
  :bind (("C-c f ]" . flymake-goto-next-error)
         ("C-c f [" . flymake-goto-prev-error)
         ("C-c f b" . flymake-show-buffer-diagnostics)
         ("C-c f p" . flymake-show-project-diagnostics)
         :map flymake-mode-map
         ("<left-fringe> <mouse-1>" . nil)
         ("<right-fringe> <mouse-1>" . nil))
  :config
  (advice-add 'flymake-show-buffer-diagnostics :filter-args
              #'+flymake-show-buffer-diagnostics-single-a)
  (setq flymake-show-diagnostics-at-end-of-line 'short))

;; [direnv] Buffer-local project environments
(use-package envrc
  :straight t
  :init
  (defun +envrc-enable-once ()
    ;; Respect `emacs-call' cold-open suppression (`vc-handled-backends' nil);
    ;; hydration activates `envrc-mode' asynchronously right after.
    (when (or vc-handled-backends (not buffer-file-name))
      (remove-hook 'find-file-hook #'+envrc-enable-once)
      (remove-hook 'dired-mode-hook #'+envrc-enable-once)
      (remove-hook 'eshell-mode-hook #'+envrc-enable-once)
      (unless (bound-and-true-p envrc-global-mode)
        (envrc-global-mode 1))
      (when (and (or buffer-file-name (derived-mode-p 'dired-mode 'eshell-mode))
                 (not (bound-and-true-p envrc-mode)))
        (envrc-mode 1))))
  (add-hook 'find-file-hook #'+envrc-enable-once -90)
  (add-hook 'dired-mode-hook #'+envrc-enable-once -90)
  (add-hook 'eshell-mode-hook #'+envrc-enable-once -90)
  (run-with-idle-timer 0.5 nil
                       (lambda ()
                         (unless (bound-and-true-p envrc-global-mode)
                           (envrc-global-mode 1)))))

(provide 'init-emacs-prog)
