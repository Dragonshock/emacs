;;; -*- lexical-binding: t -*-

;; [vc-mode] Version control interface
(use-package vc
  :init
  (setq vc-handled-backends '(Git)
        vc-consult-headers nil)
  :config
  (setq vc-allow-async-revert t
        vc-allow-rewriting-published-history t
        vc-dir-auto-hide-up-to-date 'revert))

;; [git-link] Get remote repo URL for buffer location
(use-package git-link
  :straight t
  :bind (("C-, g l" . git-link)
         ("C-, g c" . git-link-commit)
         ("C-, g h" . git-link-homepage)))

;; [diff-hl] Highlight uncommitted changes using VC
(use-package diff-hl
  :straight t
  :init
  (defun +diff-hl-enable-once ()
    ;; Defer `global-diff-hl-mode' (~53-82ms at startup) until the first real
    ;; file visit or idle; skip while `emacs-call' suppresses `vc-handled-backends'.
    (when vc-handled-backends
      (remove-hook 'find-file-hook #'+diff-hl-enable-once)
      (unless (bound-and-true-p global-diff-hl-mode)
        (global-diff-hl-mode 1))
      (when (and buffer-file-name (not (bound-and-true-p diff-hl-mode)))
        (diff-hl-mode 1)
        (diff-hl-update-once))))
  (add-hook 'find-file-hook #'+diff-hl-enable-once -90)
  (run-with-idle-timer 1.5 nil
                       (lambda ()
                         (unless (bound-and-true-p global-diff-hl-mode)
                           (global-diff-hl-mode 1))))
  :hook ((vc-dir-mode  . diff-hl-dir-mode)
         (dired-mode   . diff-hl-dired-mode))
  :bind (:map diff-hl-mode-map
              ("C-c v v" . diff-hl-show-hunk)
              ("C-c v r" . diff-hl-revert-hunk)
              ("C-c v [" . diff-hl-previous-hunk)
              ("C-c v ]" . diff-hl-next-hunk)
              ("C-c v s" . diff-hl-stage-current-hunk))
  :config
  (setq
   ;; A slightly faster algorithm for diffing
   vc-git-diff-switches '("--histogram")
   ;; Use margins in terminal frames where fringes don't exist.
   diff-hl-fallback-to-margin t
   ;; Run `git diff' asynchronously on the main thread (Emacs 31.1+);
   ;; remote files and `with-editor' buffers stay inhibited by default.
   diff-hl-update-async t)

  (defun +diff-hl--vc-face (type _pos)
    (pcase type
      ('insert 'diff-refine-added)
      ('delete 'diff-refine-removed)
      ('change 'diff-refine-changed)))
  (setq diff-hl-fringe-face-function #'+diff-hl--vc-face
        diff-hl-fringe-reference-face-function #'+diff-hl--vc-face)

  ;; Integration with magit
  (with-eval-after-load 'magit
    (add-hook! magit-post-refresh-hook #'diff-hl-magit-post-refresh))

  ;; Update on unfocused -> focused transitions only, coalescing via
  ;; `diff-hl-update-once' with any revert triggered by `+auto-revert-after-focus-h'.
  (defvar +diff-hl--frame-focused-p nil)
  (defun +diff-hl-update-after-focus-change ()
    (let ((focused (and (seq-some #'frame-focus-state (frame-list)) t)))
      (when (and focused (not +diff-hl--frame-focused-p))
        (cond ((bound-and-true-p diff-hl-mode)
               (diff-hl-update-once))
              ((bound-and-true-p diff-hl-dir-mode)
               (diff-hl-dir-update))
              ((bound-and-true-p diff-hl-dired-mode)
               (diff-hl-dired-update))))
      (setq +diff-hl--frame-focused-p focused)))
  (add-function :after after-focus-change-function
                #'+diff-hl-update-after-focus-change))

;; [magit] Version control interface
(use-package magit
  :straight t
  :require-incrementally
  (compat with-editor eieio transient
          magit-section magit-base magit-git magit-mode magit-process
          git-commit magit-transient magit-margin magit-autorevert magit-core
          magit-diff magit-log magit-wip magit-apply magit-repos t)
  :bind (("C-x g" . magit))
  :hook ((magit-process-mode . goto-address-mode))
  :config
  (setq
   ;; dont paint whitespace
   magit-diff-paint-whitespace nil
   ;; Don't autosave repo buffers. This is too magical
   magit-save-repository-buffers nil
   ;; Don't display parent/related refs in commit buffers; they are rarely helpful and only add to runtime costs.
   magit-revision-insert-related-refs nil
   magit-diff-use-indicator-faces t
   magit-diff-highlight-trailing nil
   ;; Word-level refine for all hunks (also required by `abridge-diff')
   magit-diff-refine-hunk 'all)

  ;; Exterminate Magit buffers
  (defun +magit-kill-buffers (&rest _)
    "Restore window configuration and kill all Magit buffers.
The major-mode check has to run before restoring the window
configuration: the restore switches to the previous buffer, so
checking afterwards would test the wrong buffer and never kill."
    (interactive)
    (let ((status-p (eq major-mode 'magit-status-mode))
          buffers)
      ;; `magit-mode-get-buffers' filters by the current buffer's
      ;; `magit-toplevel', so collect the list before the restore
      ;; switches buffers, for the same reason as the mode check.
      (when status-p
        (setq buffers (magit-mode-get-buffers)))
      (magit-restore-window-configuration)
      (when status-p
        (mapc (lambda (buf)
                (with-current-buffer buf
                  (if (and magit-this-process
                           (eq (process-status magit-this-process) 'run))
                      (bury-buffer buf)
                    (kill-buffer buf))))
              buffers))))
  (setq magit-bury-buffer-function #'+magit-kill-buffers)

  (defun +toggle-magit-difftastic ()
    "Toggle `magit-difftastic-mode' in Magit buffers."
    (interactive)
    (magit-difftastic-mode
     (if magit-difftastic-mode -1 1)))
  (transient-append-suffix 'magit-diff '(-1 -1)
    [("D" "Difftastic Diff" +toggle-magit-difftastic)]))

(use-package magit-difftastic
  :straight (:host github :repo "rschmukler/magit-difftastic")
  :after magit
  :config
  (setq magit-difftastic-display "inline"
        magit-difftastic-line-numbers nil
        magit-difftastic-syntax-highlight nil))

;; Use the GitHub CLI credential directly.  Keep the token in memory only
;; and fetch it lazily.
(use-package ghub
  :straight t
  :preface
  (defvar +ghub-gh-token-cache nil)

  (defun +ghub--token-from-gh-cli ()
    "Return the GitHub CLI token, caching it for this Emacs session."
    (or +ghub-gh-token-cache
        (let ((gh (or (executable-find "gh")
                      (user-error "GitHub CLI executable not found"))))
          (with-temp-buffer
            (let ((status (call-process gh nil '(t nil) nil
                                        "auth" "token" "--hostname" "github.com"))
                  (token (string-trim (buffer-string))))
              (unless (and (eql status 0) (not (string-empty-p token)))
                (user-error "Failed to retrieve GitHub CLI token (exit %s); run `gh auth login'" status))
              (setq +ghub-gh-token-cache token))))))
  :config
  (defadvice! +ghub-token-from-gh-cli-a (fn host username package
                                            &optional nocreate forge)
    :around #'ghub--token
    "Use `gh auth token' directly for github.com; otherwise call FN."
    (if (and (memq forge '(nil github))
             (or (null host)
                 (member host '("api.github.com" "github.com"))))
        (+ghub--token-from-gh-cli)
      (funcall fn host username package nocreate forge))))

(use-package forge
  :straight t
  :commands (forge-dispatch forge-pull forge-add-repository)
  :preface
  (defun +forge-ensure-loaded-h ()
    "Load Forge before the first Magit status buffer renders sections."
    (unless (featurep 'forge)
      (require 'forge)))
  :hook (magit-status-mode . +forge-ensure-loaded-h)
  :init
  (setq forge-post-fallback-directory
        (no-littering-expand-var-file-name "forge/drafts/"))
  (make-directory forge-post-fallback-directory t)
  :custom-face
  (forge-topic-label ((t (:inherit variable-pitch :height 0.9 :width condensed :weight regular :underline unspecified)))))

;; Show TODOs in magit
(use-package magit-todos
  :straight t
  :commands magit-todos-mode
  :preface
  (defun +magit-todos-enable-h ()
    "Enable `magit-todos-mode' once on the first Magit status buffer."
    (remove-hook 'magit-status-mode-hook #'+magit-todos-enable-h)
    (unless (bound-and-true-p magit-todos-mode)
      (magit-todos-mode 1)
      ;; `run-hooks' does not invoke functions newly appended during the active
      ;; hook pass, so register the kill-buffer hook on this first buffer.
      (magit-todos--add-to-status-buffer-kill-hook)))
  :hook (magit-status-mode . +magit-todos-enable-h)
  :init
  (setq magit-todos-update nil))

;; [remoto] Browse GitHub repositories without cloning
(use-package remoto
  :straight t
  :config
  ;; remoto 2.5 removed `remoto--find-github-token'.  GitHub tokens are now
  ;; read by `remoto--find-token'; keep taking them from `gh auth token'.
  (defun +remoto-github-token-from-gh-cli (fn forge)
    "Return the GitHub CLI token for a GitHub or Gist FORGE; otherwise call FN."
    ;; `remoto-forgejo' includes `remoto-github', so the type predicate is
    ;; true for Codeberg too.  Match GitHub and Gist forges by name.
    (if (memq (remoto-forge-name forge) '(github gist))
        (+ghub--token-from-gh-cli)
      (funcall fn forge)))
  (advice-add #'remoto--warm-auth :override #'ignore)
  (advice-add #'remoto--find-token :around #'+remoto-github-token-from-gh-cli))

;; [smerge] Highlight all the conflicted regions for git
(use-package smerge-mode
  :preface
  (defun +smerge-flymake-backend (report-fn &rest _args)
    "Report unresolved merge conflicts in the current buffer."
    (let (diagnostics)
      (save-excursion
        (goto-char (point-min))
        (while (smerge-find-conflict)
          (let ((beg (match-beginning 0)))
            (push (flymake-make-diagnostic
                   (current-buffer) beg
                   (save-excursion (goto-char beg) (line-end-position))
                   'flymake-error "Unresolved merge conflict")
                  diagnostics))))
      (funcall report-fn (nreverse diagnostics))))

  (defun +smerge-flymake-setup-h ()
    "Add the Smerge Flymake backend to a conflicted buffer."
    (when smerge-mode
      (add-hook 'flymake-diagnostic-functions
                #'+smerge-flymake-backend nil t)
      (if (bound-and-true-p flymake-mode)
          (flymake-start)
        (flymake-mode 1))))

  (defun +smerge-try-smerge ()
    (when (and buffer-file-name
               (< (buffer-size) (* 1024 1024))
               (save-excursion
                 (goto-char (point-min))
                 (re-search-forward "^<<<<<<< " nil t))
               (vc-backend buffer-file-name))
      (require 'smerge-mode)
      (smerge-mode 1)))
  :hook ((find-file . +smerge-try-smerge)
         (smerge-mode . +smerge-flymake-setup-h)))

;; [git-modes] Git configuration major modes
(use-package git-modes
  :straight t)

;; [abridge-diff]
(use-package abridge-diff
  :straight t
  :commands abridge-diff-mode
  :preface
  (defun +abridge-diff-setup-h ()
    "Enable `abridge-diff-mode' once and hide abridged text in this buffer."
    (remove-hook 'magit-diff-mode-hook #'+abridge-diff-setup-h)
    (remove-hook 'magit-status-mode-hook #'+abridge-diff-setup-h)
    (unless (bound-and-true-p abridge-diff-mode)
      (abridge-diff-mode 1)
      (abridge-diff-enable-hiding)))
  :hook ((magit-diff-mode magit-status-mode) . +abridge-diff-setup-h))

(provide 'init-emacs-vcs)
