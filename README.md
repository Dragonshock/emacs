# Emacs configuration

Single source of truth: [`emacs-config.org`](emacs-config.org). `early-init.el`,
`init.el`, and the 24 `core/*.el` modules are tangled from it and already
committed in git, so a fresh clone can start directly without tangling first. Do
not edit the generated `.el` files directly — edit `emacs-config.org` and
re-tangle.

## System dependencies

The configuration starts without any optional tool: modules that need a missing
program skip themselves instead of failing. Install what you actually use.

### Required

| Tool | Why |
|---|---|
| Emacs 31.1+ | the config uses 31-only APIs; build with `--with-modules --with-tree-sitter --with-native-compilation` |
| git | `straight.el` clones all packages |
| `make` + a C compiler (`cc`) | native compilation and optional native modules (`liberime`, `emureader`, `ghostel`) |
| `libgccjit` | native compilation (bundled by Nix/Homebrew builds) |
| network access on first start | `straight.el` installs packages pinned in `straight/versions/default.el`, including the `Dragonshock/modus-themes` fork (no local checkout needed) |

### Recommended

| Tool | Used by |
|---|---|
| `ripgrep` (`rg`) | `consult-ripgrep`, `agent-recall` |
| `fd` | `consult-fd` |
| `gh` | `ghub`/`forge` GitHub tokens |
| `sqlite3` | reading Magpie's model picker |
| `coreutils` (`gls` on macOS) | `dired` long listing on macOS |
| `zstd` | archive handling |
| `aspell` (with an English dict, e.g. `en_US`) | `ispell`/`flyspell` (guarded so missing `aspell` does not fail writing hooks) |
| `fish` | `exec-path-from-shell` (falls back to `$SHELL`, then `shell-file-name`) |
| `pkg-config` | locating `librime` and `mupdf` headers/libs for native module builds |
| `direnv` | `envrc` buffer-local project environments |
| `uv` | Python tooling and `uv run --script` helper scripts |

### Optional, by feature

- Native / IME: `librime` + `pkg-config` + `~/.config/emacs/rime/` schema data (`liberime`/`rimel`; isolated from macOS Squirrel's `~/Library/Rime/` to avoid LevelDB lock conflicts and Snappy compression incompatibility; static schema assets can be declaratively linked via `nix-config`'s Home Manager `rime.nix` module or placed manually; supports Homebrew and Nix, skipped safely if missing)
- Document reader: `mupdf >= 1.26.0` + `pkg-config` (`emureader`; supports Homebrew and Nix, skipped safely if missing)
- Markdown / ETAF: `etaf-md` renders Mermaid and MathJax through its QuickJS native module — install after startup with `M-x etaf-install-native` (verify with `M-x etaf-install-doctor`)
- Preview: Emacs built with `--with-xwidgets` enables inline `xwidget-webkit` Org/Markdown preview (`emacs-preview`; falls back to external browser or `etaf-md` in TTY)
- Mail: `mu`, `msmtp`, `mbsync` (`mu4e`)
- Passwords: `gpg` + `pinentry` (`~/.authinfo.gpg`)
- Writing: `typst`, a TeX distribution (`pdflatex`) + `dvisvgm` (Org LaTeX previews), `mermaid-cli` (`mmdc`)
- Languages: `rust-analyzer`, `jdtls`, `clangd`, `pyright` (`eglot`); `python3` + `jupyter`
- Terminal: `ghostty` (`ghostel`), plus `zig`/`make` if the module must be built
- Telegram: `cmake` + TDLib (`telega`)
- Git extras: `difftastic` (`magit-difftastic`)
- Fonts: `PragmataPro` / `PragmataPro Liga` (commercial; falls back automatically to `SF Mono` / `Menlo` when unavailable), `LXGW WenKai` (CJK)

Missing helper scripts (`scripts/hn-elfeed.py`, `scripts/install-telega-tdlib`,
`scripts/update-elfeed-feeds`) only disable the related commands; they are not
required for startup.

### Quick install

macOS (Homebrew). Homebrew's `emacs` may lag behind 31.1; prefer
[emacs-plus](https://github.com/d12frosted/homebrew-emacs-plus) or Nix:

```sh
brew install git ripgrep fd gh sqlite3 coreutils zstd aspell pkg-config \
             direnv uv mu isync msmtp gnupg typst python3
```

Nix:

```sh
nix profile install nixpkgs#emacs nixpkgs#git nixpkgs#ripgrep nixpkgs#fd \
  nixpkgs#gh nixpkgs#sqlite nixpkgs#coreutils nixpkgs#zstd nixpkgs#aspell \
  nixpkgs#pkg-config nixpkgs#direnv nixpkgs#uv nixpkgs#mu nixpkgs#isync \
  nixpkgs#msmtp nixpkgs#gnupg nixpkgs#typst nixpkgs#python3
```

For optional native modules, also install `mupdf` (`>= 1.26.0`, for `emureader`)
and/or `librime` (for `liberime`/`rimel`) via Homebrew or Nix.

## Install

1. Clone the repository to `~/.config/emacs` (or anywhere and start Emacs with
   `--init-directory`). `early-init.el`, `init.el`, and `core/*.el` are already
   committed in git, so tangling is not needed on initial install.
2. Install the privacy pre-push hook (git hooks are not cloned automatically):

   ```sh
   cd ~/.config/emacs
   ln -sf ../../scripts/git-hooks/pre-push .git/hooks/pre-push
   ```

3. Start Emacs. `straight.el` clones and compiles all packages on first launch
   — including `Dragonshock/modus-themes` — honoring `straight/versions/default.el`.
   To sync an existing checkout to the lockfile later, run
   `M-x straight-thaw-versions`.
4. Optional post-install setup (everything degrades gracefully when omitted):
   - Run `M-x etaf-install-native` to install the QuickJS native module used by
     `etaf-md` (check status with `M-x etaf-install-doctor`).
   - Create `private.el` (gitignored) for personal identity settings (e.g. mail
     addresses) and `~/.authinfo.gpg` for encrypted credentials.
   - Populate `~/.config/emacs/rime/` (isolated Emacs Rime schemas, kept
     separate from macOS Squirrel's `~/Library/Rime/`) or `~/org/agenda/` if
     used; missing agenda files are skipped automatically.

## Verify

```sh
sh scripts/test-init-load.sh
```

Loads the whole configuration in batch mode and asserts the theme and a few
key settings.

## Layout

```
emacs-config.org              source of truth (prose + code)
early-init.el                 committed tangle output: startup tuning
init.el                       committed tangle output: module loader
core/                         committed tangle output: 24 configuration modules
scripts/                      regression tests (test-init-*.sh) and git-hooks/pre-push
etc/                          local static snippets (gitignored except tracked templates)
var/                          runtime data (gitignored)
rime/                         isolated Emacs Rime data directory (gitignored, kept separate from system Squirrel)
straight/versions/default.el  committed straight.el package lockfile
straight/                     cloned repos and build artifacts (gitignored, rebuildable)
```

## Editing

Only tangle after editing `emacs-config.org`. Edit `emacs-config.org`, run
`C-c C-v C-t` (`org-babel-tangle`), and restart Emacs. A prose-only change must
leave `git diff core/` empty.

For headless / CLI tangling:

```sh
cd ~/.config/emacs
emacs -Q --batch --eval '(progn (require (quote ob-tangle)) \
  (setq org-confirm-babel-evaluate nil) \
  (org-babel-tangle-file "emacs-config.org"))'
```
