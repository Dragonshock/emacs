;;; -*- lexical-binding: t -*-

;; [dired] File manager
(use-package dired
  :bind (:map dired-mode-map
              ("C-c C-p" . wdired-change-to-wdired-mode)
              ;; Emacs-native commands worth a key (they exist upstream, just unbound):
              ;; create a file here, open the file at point with the OS, VC next-action.
              ("C-+" . dired-create-empty-file)
              ("C-<return>" . dired-do-open)
              ("C-x v v" . dired-vc-next-action))
  :config
  (setq
   ;; Always delete and copy recursively
   dired-recursive-deletes 'top
   dired-recursive-copies 'always
   ;; Move between two dired buffer quickly
   dired-dwim-target t
   ;; don't prompt to revert, just do it
   dired-auto-revert-buffer #'dired-buffer-stale-p
   ;; symlink
   dired-hide-details-hide-symlink-targets nil
   ;; free disk
   dired-free-space nil
   ;; Deleting goes to the system trash instead of `rm' (recoverable on macOS).
   delete-by-moving-to-trash t
   ;; Emacs 29+: drag files out of Dired.
   dired-mouse-drag-files t
   ;; `dired-do-revert-buffer': skip auto-revert for remote (TRAMP) dirs, where a
   ;; round-trip per revisit is expensive and often times out.
   dired-do-revert-buffer (lambda (dir) (not (file-remote-p dir))))

  (if (executable-find "gls")
      ;; `insert-directory-program' is initialized via `custom-initialize-delay'
      ;; in `startup.el' BEFORE `early-init.el' / `exec-path-from-shell', so in
      ;; macOS GUI/daemon Emacs it freezes to BSD "ls".  Set it explicitly now
      ;; that `exec-path' has been populated by `init-emacs-core'.
      (setq insert-directory-program "gls"
            dired-use-ls-dired t
            dired-listing-switches "-alh --group-directories-first")
    ;; Suppress the warning: `ls does not support --dired'.
    (setq dired-use-ls-dired nil)))

;; [dired-git-info] Show git info in dired
(use-package dired-git-info
  :straight t
  :after dired
  :bind (:map dired-mode-map
              ("G" . dired-git-info-mode))
  :config
  (setq dgi-commit-message-format "%h %cs %s"
        dgi-auto-hide-details-p nil))

;; [dired-aux] Extra Dired functionality
(use-package dired-aux
  :after dired
  :config
  ;; Ask whether destination dirs should get created when copying/removing files.
  (setq dired-create-destination-dirs 'ask
        dired-vc-rename-file t
        ;; `C-s' in Dired searches filenames, not buffer text (dwim = only here).
        dired-isearch-filenames 'dwim
        ;; Emacs 29+: treat a trailing slash in the target as "create the dir".
        dired-create-destination-dirs-on-trailing-dirsep t))

;; [dired-x] Extra Dired functionality
(use-package dired-x
  :after dired
  :bind (:map dired-mode-map
              ("." . dired-omit-mode)
              ("I" . dired-do-info))
  :config
  (setq dired-omit-verbose nil
        ;; hide dot files
        dired-omit-files "^\\..*\\'"
        ;; Disable the prompt about killing the Dired buffer for a deleted directory.
        dired-clean-confirm-killing-deleted-buffers nil
        ;; prot's dired setting: keep dired-x from rebinding keys behind our back
        ;; (`dired-clean-up-buffers-too' already defaults to t; `dired-bind-man' and
        ;; `dired-bind-info' are obsolete since Emacs 29.1 and no longer read).
        dired-x-hands-off-my-keys t))

;; [wdired] Editable Dired buffer
(use-package wdired
  :after dired
  :config
  (setq wdired-allow-to-change-permissions t
        wdired-create-parent-directories t))

;; [image-dired] Thumbnail grid, externally-opened previews
(use-package image-dired
  :after dired
  :bind (:map image-dired-thumbnail-mode-map
              ("RET" . image-dired-thumbnail-display-external))
  :config
  (setq image-dired-thumbnail-storage 'standard
        ;; macOS: `open' instead of prot's Linux `xdg-open'.
        image-dired-external-viewer "open"
        image-dired-thumb-margin 2
        image-dired-thumb-relief 0
        image-dired-thumbs-per-row 4))

;; [fd-dired] Using `fd' with `find-dired'
(use-package fd-dired
  :straight t
  :bind ([remap find-dired] . fd-dired))

;; [dired-subtree] Expand/collapse directory subtrees in place
(use-package dired-subtree
  :straight t
  :after dired
  :bind (:map dired-mode-map
              ("TAB" . dired-subtree-toggle)
              ("S-TAB" . dired-subtree-remove)
              ("S-<tab>" . dired-subtree-remove)
              ("<backtab>" . dired-subtree-remove))
  ;; No depth backgrounds: the depth faces are hardcoded dark greens
  ;; (#252e30 ...) that ignore the theme.  The line prefix still nests.
  :custom
  (dired-subtree-use-backgrounds nil)
  :config
  (setq dired-subtree-line-prefix "  |  "))

;; [ffx] `dired-collapse'-style folding for file-name completion.
;; When a directory holds a single sub-directory chain (ignoring the same
;; entries `dired-omit-mode' hides), offer an extra candidate that jumps
;; straight to the end of the chain, alongside the normal one-level candidate.
;; e.g. when "a/" only ever contains "a/b/c/d/", both show up:
;;   a/
;;   a/b/c/d/
(use-package ffx
  :straight (:host github :repo "roife/ffx.el")
  :init
  (defun +ffx-enable-once ()
    (remove-hook 'minibuffer-setup-hook #'+ffx-enable-once)
    (unless (bound-and-true-p ffx-mode)
      (ffx-mode 1)))
  (add-hook 'minibuffer-setup-hook #'+ffx-enable-once -90)
  (run-with-idle-timer 1.0 nil #'+ffx-enable-once))

;; [diredfl] Make dired colorful
(use-package diredfl
  :straight t
  :hook (dired-mode . diredfl-mode))

;; [dired-preview] Preview the file at point
(use-package dired-preview
  :straight t
  :hook (dired-mode . dired-preview-mode)
  :bind (:map dired-mode-map ("V" . dired-preview-mode))
  :config
  (setq dired-preview-trigger-on-start nil
        dired-preview-max-size (* (expt 2 20) 10)
        dired-preview-delay 0.5))

(provide 'init-emacs-dired)
