#!/bin/sh
# Regression test: the config must load to the end of init.el in batch.
#
# Failure it pins (2026-11-21): `require init-theme' killed startup with
#   "Unable to find theme file for 'ashen-night'"
# because `init-theme' calls +load-theme immediately, while `use-package ashen'
# was only declared ~200 org lines later inside init-ui (never reached).
#
# Run: cd ~/.config/emacs && sh scripts/test-init-load.sh
# Exit: 0 = all assertions pass, 1 = at least one failed.

set -u

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
out=$(mktemp "${TMPDIR:-/tmp}/init-load.XXXXXX")
trap 'rm -f "$out"' EXIT INT TERM

cd "$repo_dir" || exit 1

emacs -Q --batch --init-directory="$repo_dir" -l early-init.el -l init.el \
      --eval '(princ "REACHED-END\n")' \
      --eval '(princ (format "THEMES=%S\n" custom-enabled-themes))' \
      --eval '(dolist (pkg (quote (tramp seq jsonrpc peg))) (princ (format "BUILTIN-LOC:%s=%s\n" pkg (or (locate-library (symbol-name pkg)) "nil"))))' >"$out" 2>&1
status=$?

fail=0
check() { # check <PASS|FAIL> <description>
    if [ "$1" = PASS ]; then
        printf 'PASS  %s\n' "$2"
    else
        printf 'FAIL  %s\n' "$2"
        fail=1
    fi
}

if [ "$status" -eq 0 ]; then
    check PASS "exit code is 0 (got $status)"
else
    check FAIL "exit code is 0 (got $status)"
fi

if grep -qF 'REACHED-END' "$out"; then
    check PASS "output contains REACHED-END"
else
    check FAIL "output contains REACHED-END"
fi

if grep -qF 'Unable to find theme file' "$out"; then
    check FAIL "output does not contain 'Unable to find theme file'"
else
    check PASS "output does not contain 'Unable to find theme file'"
fi

if grep -qF 'Two different recipes given for' "$out"; then
    check FAIL "output does not contain 'Two different recipes given for'"
else
    check PASS "output does not contain 'Two different recipes given for'"
fi

if grep -qF 'Cannot open load file: ashen' "$out"; then
    check FAIL "output does not contain 'Cannot open load file: ashen'"
else
    check PASS "output does not contain 'Cannot open load file: ashen'"
fi

# Package manager migrated from straight.el to built-in package.el + :vc.
if [ -f "$repo_dir/core/init-emacs-package.el" ] && [ ! -f "$repo_dir/core/init-emacs-straight.el" ]; then
    check PASS "init-emacs-package.el present and init-emacs-straight.el removed"
else
    check FAIL "init-emacs-package.el present and init-emacs-straight.el removed"
fi

# corfu and vertico should use standard MELPA packages (no custom :straight/:vc override).
for pkg in corfu vertico; do
    override=$(awk -v pkg="$pkg" 'index($0, "(use-package " pkg) == 1 {found=1; next}
                                 found && /^\(/{exit}
                                 found && /:(straight|vc|files)/{print; exit}' \
                    "$repo_dir/emacs-config.org")
    if [ -z "$override" ]; then
        check PASS "$pkg uses standard MELPA package (no custom :straight/:vc/:files)"
    else
        check FAIL "$pkg uses standard MELPA package (got: $override)"
    fi
done

# Built-in packages must resolve to Emacs's own lisp/ tree rather than elpa/ or straight/.
for pkg in tramp seq jsonrpc peg; do
    loc=$(sed -nE "s/^BUILTIN-LOC:${pkg}=//p" "$out" | head -n 1)
    case "$loc" in
        ""|"nil"|*"/elpa/"*|*"/straight/"*)
            check FAIL "$pkg resolves to built-in Emacs library (got: ${loc:-missing})" ;;
        *)
            check PASS "$pkg resolves to built-in Emacs library" ;;
    esac
done

# Exit 0 alone cannot tell "theme loaded" from "theme silently skipped":
# assert the theme really is enabled.  Batch mode has no graphical frame, so
# `+load-theme' picks `+tty-theme' (fall back to `+gui-theme' if it is gone).
expected_theme=$(sed -nE "s/^\(defcustom \+tty-theme '([a-z0-9-]+).*/\1/p" \
                   "$repo_dir/core/init-emacs-theme.el" | head -n 1)
[ -n "$expected_theme" ] || expected_theme=$(sed -nE "s/^\(defcustom \+gui-theme '([a-z0-9-]+).*/\1/p" \
                   "$repo_dir/core/init-emacs-theme.el" | head -n 1)
if [ -n "$expected_theme" ] && grep -qF "THEMES=($expected_theme)" "$out"; then
    check PASS "$expected_theme is enabled (THEMES=($expected_theme))"
else
    check FAIL "${expected_theme:-+theme} is enabled (got: $(grep -o 'THEMES=.*' "$out" || echo 'no THEMES line'))"
fi

if [ "$fail" -ne 0 ]; then
    printf '\n--- emacs output (%s) ---\n' "$out"
    cat "$out"
    printf '\nRESULT: FAIL\n'
    exit 1
fi

printf '\nRESULT: PASS\n'
exit 0
