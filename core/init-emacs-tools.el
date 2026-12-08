;;; -*- lexical-binding: t -*-

;; [emureader] read docs in emacs.  The package renamed from `reader' and
;; its module from `render-core' to `emureader-dyn' (see its Makefile).  The
;; upstream repository was renamed from `emacs-reader' to `emureader'; the old
;; URL still redirects, but :repo names the current one.  :local-repo keeps the
;; existing clone directory and lockfile key.
(defun +emureader-pre-build-command ()
  "Return the `:pre-build' command list for `emureader', or nil if unavailable.
Prefers Home Manager's `mupdf.pc', then Homebrew's `mupdf', then system
`pkg-config', then an already-built `emureader-dyn' module.  Uses the
`module' Makefile target to skip `checkdoc' and avoid `.elc' repo pollution."
  (when module-file-suffix
    (let* ((hm-pkgconfig
            (expand-file-name
             "~/.local/state/home-manager/gcroots/current-home/home-path/lib/pkgconfig"))
           (root (or (bound-and-true-p straight-base-dir) user-emacs-directory))
           (dyn (concat "emureader-dyn" module-file-suffix)))
      (cond
       ((file-exists-p (expand-file-name "mupdf.pc" hm-pkgconfig))
        (list "make" "module" "CC=cc" "USE_PKGCONFIG=yes"
              (concat "PKG_CONFIG_PATH=" hm-pkgconfig)))
       ((or (file-exists-p "/opt/homebrew/opt/mupdf/include/mupdf/fitz/version.h")
            (file-exists-p "/usr/local/opt/mupdf/include/mupdf/fitz/version.h")
            (and (executable-find "brew")
                 (eql 0 (call-process "brew" nil nil nil "--prefix" "mupdf"))))
        '("make" "module" "CC=cc"))
       ((and (executable-find "pkg-config")
             (eql 0 (call-process "pkg-config" nil nil nil "--exists" "mupdf")))
        '("make" "module" "CC=cc" "USE_PKGCONFIG=yes"))
       ((or (file-exists-p (expand-file-name (concat "straight/build/emureader/" dyn) root))
            (file-exists-p (expand-file-name (concat "straight/repos/emacs-reader/" dyn) root)))
        '("make" "module" "CC=cc"))))))

(if-let* ((pre-build (+emureader-pre-build-command)))
    (use-package emureader
      :straight `(emureader :type git :host codeberg :repo "MonadicSheep/emureader"
                            :package "emureader" :local-repo "emacs-reader"
                            :files (:defaults ,(concat "emureader-dyn" module-file-suffix))
                            :pre-build ,pre-build))
  (message "init-emacs-tools: mupdf not found; skipping emureader"))

(let ((emacs-call-dir (expand-file-name "~/repo/local/emacs-call/code-root/v1/elisp")))
  (when (file-directory-p emacs-call-dir)
    (add-to-list 'load-path emacs-call-dir)
    (require 'emacs-call nil t)))

(provide 'init-emacs-tools)
