;;; -*- lexical-binding: t -*-

;; [emureader] read docs in emacs.  The package renamed from `reader' and
;; its module from `render-core' to `emureader-dyn' (see its Makefile).  The
;; upstream repository was renamed from `emacs-reader' to `emureader'; the old
;; URL still redirects, but the `:vc' URL names the current one.
(defun +emureader-pre-build-command ()
  "Return the package-vc `:shell-command' for `emureader', or nil if unavailable.
Prefers Home Manager's `mupdf.pc', then Homebrew's `mupdf', then system
`pkg-config', then an already-built `emureader-dyn' module.  Uses the
`module' Makefile target to skip `checkdoc' and avoid `.elc' repo pollution."
  (when module-file-suffix
    (let* ((hm-pkgconfig
            (expand-file-name
             "~/.local/state/home-manager/gcroots/current-home/home-path/lib/pkgconfig"))
           (dyn (concat "emureader-dyn" module-file-suffix))
           (built-p
            (or (seq-some (lambda (root)
                            (and root (file-exists-p (expand-file-name dyn root))))
                          (delq nil
                                (list package-user-dir
                                      (expand-file-name "elpa" user-emacs-directory)
                                      (bound-and-true-p straight-build-dir))))
                (and (file-expand-wildcards
                      (expand-file-name (concat "elpa/*/" dyn) user-emacs-directory))
                     t))))
      (cond
       ((file-exists-p (expand-file-name "mupdf.pc" hm-pkgconfig))
        (format "make module CC=cc USE_PKGCONFIG=yes PKG_CONFIG_PATH=%s"
                (shell-quote-argument hm-pkgconfig)))
       ((or (file-exists-p "/opt/homebrew/opt/mupdf/include/mupdf/fitz/version.h")
            (file-exists-p "/usr/local/opt/mupdf/include/mupdf/fitz/version.h")
            (and (executable-find "brew")
                 (eql 0 (call-process "brew" nil nil nil "--prefix" "mupdf"))))
        "make module CC=cc")
       ((and (executable-find "pkg-config")
             (eql 0 (call-process "pkg-config" nil nil nil "--exists" "mupdf")))
        "make module CC=cc USE_PKGCONFIG=yes")
       (built-p "make module CC=cc")))))

(if-let* ((build-command (+emureader-pre-build-command)))
    (progn
      ;; `emureader' is on GNU ELPA, whose archive spec has no
      ;; `:shell-command'; register the probed command before installing.
      (+package-vc-register
       `(emureader :url "https://codeberg.org/MonadicSheep/emureader"
                   :shell-command ,build-command :main-file "emureader.el"))
      (use-package emureader
        :vc (:url "https://codeberg.org/MonadicSheep/emureader" :rev :newest)))
  (message "init-emacs-tools: mupdf not found; skipping emureader"))

(let ((emacs-call-dir (expand-file-name "~/repo/local/emacs-call/code-root/v1/elisp")))
  (when (file-directory-p emacs-call-dir)
    (add-to-list 'load-path emacs-call-dir)
    (require 'emacs-call nil t)))

(provide 'init-emacs-tools)
