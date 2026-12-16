;;; -*- lexical-binding: t -*-

;; [straight] Package manager config (should put setq before installation for `straight`)
(setq straight-check-for-modifications nil                   ; skip modification
      straight-use-package-by-default nil
      straight-vc-git-default-clone-depth '(1 single-branch) ; shadow clone
      warning-suppress-log-types '((comp))                   ; Don't display comp warnings
      straight-disable-native-compile (not (native-comp-available-p)))

;; Installation
(defvar bootstrap-version)
(let ((bootstrap-file
       (expand-file-name
        "straight/repos/straight.el/bootstrap.el"
        user-emacs-directory))
      (bootstrap-version 7))
  (unless (file-exists-p bootstrap-file)
    (with-current-buffer
        (url-retrieve-synchronously
         "https://raw.githubusercontent.com/radian-software/straight.el/develop/install.el"
         'silent 'inhibit-cookies)
      (goto-char (point-max))
      (eval-print-last-sexp)))
  (load bootstrap-file nil 'nomessage))

;; Pin Emacs 31.1 built-in packages that third-party packages otherwise pull
;; transitively from GNU ELPA (`tramp' <- tramp-rpc; `seq' <- symbol-overlay/
;; magit/transient; `jsonrpc' <- dape; `peg' <- eglot-tempel) or look up via
;; `straight--package-built-in-p' -> `finder-inf' (`cl-lib' <- eshell-z).
;; Must run AFTER bootstrap so upstream defaults (`emacs' `nadvice' `python'
;; `image-mode') are preserved.
(dolist (pkg '(tramp seq jsonrpc peg cl-lib))
  (add-to-list 'straight-built-in-pseudo-packages pkg))

;; Emacs 31.1's `package--builtins' records built-in `tramp' with placeholder
;; version `(0)' because `tramp.el' omits a `;; Version:' header (its real
;; version lives in `trampver').  Patch the entry from `trampver.el[.gz]'
;; without loading `trampver.eln' so `straight--check-dependency-versions'
;; does not emit a false "requires tramp version ..., but only have 0" warning.
(with-eval-after-load 'finder-inf
  (when-let* ((entry (assq 'tramp package--builtins))
              ((equal (aref (cdr entry) 0) '(0))))
    (let ((ver (or (when-let* ((src (locate-file "trampver" load-path '(".el.gz" ".el"))))
                     (with-temp-buffer
                       (insert-file-contents src nil 0 4096)
                       (when (re-search-forward "(defconst tramp-version \"\\([^\"]+\\)\"" nil t)
                         (match-string 1))))
                   (and (require 'trampver nil t)
                        (bound-and-true-p tramp-version)))))
      (when (stringp ver)
        (aset (cdr entry) 0 (version-to-list ver))))))

;; [use-package] config
(setq use-package-always-demand nil
      use-package-always-defer t
      use-package-expand-minimally t
      use-package-enable-imenu-support t)

;; [once] Incremental loading
(use-package once
  :straight (:host github :repo "emacs-magus/once"
                   :files (:defaults "once-use-package/*.el"))
  :demand t
  :init
  (setq once-idle-timer (if (daemonp) 1.0 5.0)
        once-incremental-run-interval 0.5
        once-use-package-keyword-aliases '(:once-require-incrementally :require-incrementally))
  :config
  (require 'once-use-package)
  (once-enable-incremental-loading))

;; [straight-overview]
(use-package straight-overview
  :straight t
  :commands (straight-overview))

(provide 'init-emacs-straight)
