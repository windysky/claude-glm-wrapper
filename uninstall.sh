#!/usr/bin/env bash
# uninstall.sh - remove what install.sh (and, on WSL, install.ps1) put on this machine.
#
# Dry run by default: it only lists what it would change. Nothing is touched
# unless --apply is given.
#
#   bash uninstall.sh                     # list targets (WSL + Windows side on WSL)
#   bash uninstall.sh --apply             # remove them
#   bash uninstall.sh --apply --wsl-only  # leave the Windows side alone
#   bash uninstall.sh --apply --comment   # comment the aliases out instead of deleting
#
# Removes only names the installers have ever written (the same lists install.sh
# and install.ps1 use to scrub their own aliases):
#   - GLM alias lines in ~/.bashrc ~/.bash_profile ~/.zshrc ~/.profile ~/.kshrc ~/.cshrc
#     (a timestamped backup of each changed file is written next to it)
#   - wrapper scripts in ~/.local/bin (claude-glm, claude-glm-5.4, ...) that set the Z.AI endpoint
#   - config folders ~/.claude-glm, ~/.claude-glm-54, ... (settings.json key copies)
#   - the GLM_API_KEY value in ~/.moai/.env.glm (the file stays; `moai glm` loses its key)
#   - ~/.claude-proxy, the local proxy the old `ccx` command installed (no key)
#   On WSL, unless --wsl-only:
#   - %USERPROFILE%\.local\bin\claude-glm*.ps1, %USERPROFILE%\.claude-glm*, %USERPROFILE%\.claude-proxy
#   - ccg*.cmd / claude-glm*.cmd shims in WindowsApps that run a claude-glm*.ps1 wrapper
#   - GLM alias lines in the PowerShell 5.1 and 7 profiles (backup written)
#
# Never touches ~/.claude, the claude binary, this repository, or a user's own
# alias. Deleting local copies does NOT revoke the Z.AI key; revoke it on the
# Z.AI website if it must stop working.

set -euo pipefail
export LC_ALL=C   # byte-wise matching: same result for CRLF, BOM and any locale
unset -f grep awk find sed tr rm cp cat 2>/dev/null || true   # use the real tools, not shell functions

APPLY=false
WINDOWS=true
ALIAS_MODE=delete

usage() { sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'; }

for arg in "$@"; do
    case "$arg" in
        --apply) APPLY=true ;;
        --wsl-only) WINDOWS=false ;;
        --comment) ALIAS_MODE=comment ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $arg (see --help)" >&2; exit 2 ;;
    esac
done

STAMP=$(date +%Y%m%d-%H%M%S)
COMMENT_PREFIX="# [glm-uninstall] "
found=0
failed=0
skipped=()

# ---- What the installers have ever written --------------------------------
# Kept in step with install.sh (managed_names / managed_value) and install.ps1
# ($managedNames / $managedWrappers / $installerOwnedPatterns).
WRAPPERS=(claude-glm claude-glm-4.5 claude-glm-4.5-air claude-glm-4.5v claude-glm-4.6
          claude-glm-4.7 claude-glm-5 claude-glm-5.1 claude-glm-5.2 claude-glm-5.3
          claude-glm-5.4 claude-glm-5-turbo claude-glm-fast)
CONFIG_DIRS=(.claude-glm .claude-glm-45 .claude-glm-45v .claude-glm-45-air .claude-glm-46
             .claude-glm-47 .claude-glm-5 .claude-glm-5-turbo .claude-glm-51 .claude-glm-52
             .claude-glm-53 .claude-glm-54 .claude-glm-fast)

NAMES='ccg|ccgD|ccgDd|ccgA|ccg45|ccg45D|ccg45Dd|ccg45A|ccg45v|ccg45vD|ccg45vDd|ccg45vA|ccg45air|ccg45airD|ccg45airDd|ccg45airA|ccg46|ccg46D|ccg46Dd|ccg46A|ccg47|ccg47D|ccg47Dd|ccg47A|ccg5|ccg5D|ccg5Dd|ccg5A|ccg5t|ccg5tD|ccg5tDd|ccg5tA|ccg51|ccg51D|ccg51Dd|ccg51A|ccg52|ccg52D|ccg52Dd|ccg52A|ccg53|ccg53D|ccg53Dd|ccg53A|ccg54|ccg54D|ccg54Dd|ccg54A|ccf|ccx'
FLAGS='--dangerously-skip-permissions( -d)?|--permission-mode auto'
WRAPPER_RE='claude-glm|claude-glm-4\.5|claude-glm-4\.5-air|claude-glm-4\.5v|claude-glm-4\.6|claude-glm-4\.7|claude-glm-5|claude-glm-5\.1|claude-glm-5\.2|claude-glm-5\.3|claude-glm-5\.4|claude-glm-5-turbo|claude-glm-fast'
VALUE="(${WRAPPER_RE})( (${FLAGS}))?|(${NAMES}) (${FLAGS})|ccx"

# bash/zsh/ksh: alias NAME='VALUE'   csh: alias NAME 'VALUE'   plus the installer's comment headers.
RC_PATTERN="^# (Claude Code|Claude-GLM) Model Switcher Aliases[[:space:]]*$"
RC_PATTERN+="|^# \(claude itself and any claude-only aliases are intentionally left untouched"
RC_PATTERN+="|^#  manage those manually in your shell rc\)"
RC_PATTERN+="|^alias (${NAMES})=['\"]?(${VALUE})['\"]?[[:space:]]*$"
RC_PATTERN+="|^alias (${NAMES}) ['\"]?(${VALUE})['\"]?[[:space:]]*$"

# PowerShell: the one-line shapes install.ps1 writes, and its headers.
PS_PATTERN="^# (Claude Code|Claude-GLM) Model Switcher Aliases[[:space:]]*$"
PS_PATTERN+="|^# (Claude Code|Claude-GLM) Danger Skip Aliases[[:space:]]*$"
PS_PATTERN+="|^# Claude-GLM Auto Mode Aliases[[:space:]]*$"
PS_PATTERN+="|^Set-Alias (${NAMES}) (${WRAPPER_RE}|ccx)[[:space:]]*$"
PS_PATTERN+="|^[[:space:]]*function[[:space:]]+(${NAMES})[[:space:]]*\{[[:space:]]*(${NAMES}) (${FLAGS}) @args \}[[:space:]]*$"
# Old ccx proxy lines are reported, never cut: their shape varied between versions.
PS_MANUAL="^[[:space:]]*function[[:space:]]+ccx([^A-Za-z0-9_]|$)|\\\\ccx\\.ps1|^# ccx multi-provider proxy function"

# A wrapper is ours only if it sets the Z.AI endpoint (the test install.sh uses, plus the .ps1 form).
WRAPPER_MARK='^[[:space:]]*(export[[:space:]]+|[$]env:)?ANTHROPIC_BASE_URL[[:space:]]*=.*api[.]z[.]ai/api/anthropic'
# A .cmd shim is ours only if it runs a claude-glm*.ps1 wrapper from %USERPROFILE%\.local\bin
# (fixed-string test: the same result whichever grep implementation is on PATH).
SHIM_MARK='\.local\bin\claude-glm'

note() { printf '%s\n' "$*"; }
skip() { skipped+=("$*"); note "  skip:  $*"; }

# do_or_list <description> <command...>
do_or_list() {
    local desc=$1; shift
    found=$((found + 1))
    if ! $APPLY; then
        note "  would: $desc"
        return 0
    fi
    if "$@"; then
        note "  done:  $desc"
    else
        note "  FAILED: $desc (file left as it was)"
        failed=$((failed + 1))
    fi
}

# Line 1 is compared without a UTF-8 BOM, every line without a trailing \r.
count_matches() {
    GLM_RE=$2 awk '{ l=$0; if (NR==1) sub(/^\357\273\277/, "", l); sub(/\r$/, "", l); if (l ~ ENVIRON["GLM_RE"]) n++ } END { print n+0 }' "$1"
}
list_matches() {
    GLM_RE=$2 awk '{ l=$0; if (NR==1) sub(/^\357\273\277/, "", l); sub(/\r$/, "", l); if (l ~ ENVIRON["GLM_RE"]) print NR ":" l }' "$1"
}
# Lines as awk counts them: an unterminated last line counts too (wc -l would not).
count_lines() { awk 'END { print NR }' "$1"; }

# Rewrite a text file without the matching lines (or with them commented out).
# Each step is checked explicitly: set -e does not apply inside a function that
# do_or_list calls from an `if`. The original is only overwritten after the new
# content has the expected line count, and through `cat >` so a symlinked rc
# keeps its link and mode.
strip_lines() {
    local file=$1 pattern=$2 tmp before hits after expected
    tmp=$(mktemp) || return 1
    before=$(count_lines "$file") || { rm -f "$tmp"; return 1; }
    hits=$(count_matches "$file" "$pattern") || { rm -f "$tmp"; return 1; }
    { cp -p -- "$file" "$file.bak-glm-$STAMP" 2>/dev/null || cp -- "$file" "$file.bak-glm-$STAMP"; } || { rm -f "$tmp"; return 1; }
    if [ "$ALIAS_MODE" = comment ]; then
        GLM_RE=$pattern GLM_PREFIX=$COMMENT_PREFIX awk '{ l=$0; if (NR==1) sub(/^\357\273\277/, "", l); sub(/\r$/, "", l); if (l ~ ENVIRON["GLM_RE"]) print ENVIRON["GLM_PREFIX"] $0; else print $0 }' "$file" > "$tmp" || { rm -f "$tmp"; return 1; }
        expected=$before
    else
        GLM_RE=$pattern awk '{ l=$0; if (NR==1) sub(/^\357\273\277/, "", l); sub(/\r$/, "", l); if (!(l ~ ENVIRON["GLM_RE"])) print $0 }' "$file" > "$tmp" || { rm -f "$tmp"; return 1; }
        expected=$((before - hits))
    fi
    after=$(count_lines "$tmp") || { rm -f "$tmp"; return 1; }
    if [ "$after" -ne "$expected" ]; then
        note "        line count $after, expected $expected — not written"
        rm -f "$tmp"; return 1
    fi
    cat -- "$tmp" > "$file" || { rm -f "$tmp"; return 1; }
    rm -f "$tmp"
}

handle_text_file() {
    local file=$1 pattern=$2 label=$3 manual=${4:-} hits
    [ -f "$file" ] || return 0
    if [ "$(tr -cd '\000' < "$file" | wc -c)" -gt 0 ]; then
        skip "$label is not plain text (UTF-16?) — check it for GLM lines by hand"
        return 0
    fi
    if [ -n "$manual" ] && [ "$(count_matches "$file" "$manual")" -gt 0 ]; then
        skip "$label has old ccx proxy line(s) — remove them by hand"
    fi
    hits=$(list_matches "$file" "$pattern")
    [ -n "$hits" ] || return 0
    note "  $label — $(printf '%s\n' "$hits" | wc -l) line(s):"
    printf '%s\n' "$hits" | sed 's/^/      /'
    do_or_list "$ALIAS_MODE those lines in $label (backup: $(basename "$file").bak-glm-$STAMP)" strip_lines "$file" "$pattern"
}

# handle_wrappers <dir> <suffix>: installer-named wrapper scripts that set the Z.AI endpoint.
handle_wrappers() {
    local dir=$1 suffix=$2 name f
    for name in "${WRAPPERS[@]}"; do
        f="$dir/$name$suffix"
        [ -f "$f" ] || continue
        if grep -qE "$WRAPPER_MARK" "$f"; then
            do_or_list "delete $f" rm -f -- "$f"
        else
            skip "$f does not set the Z.AI endpoint — not ours, left alone"
        fi
    done
}

# handle_config_dirs <home>: installer-named folders that hold nothing but settings.json.
handle_config_dirs() {
    local home=$1 name d extra
    for name in "${CONFIG_DIRS[@]}"; do
        d="$home/$name"
        [ -d "$d" ] && [ ! -L "$d" ] || continue
        extra=$(find "$d" -mindepth 1 ! -path "$d/settings.json" -print -quit)
        if [ -n "$extra" ]; then
            skip "$d holds more than settings.json — left alone (its settings.json may still hold the key)"
            continue
        fi
        do_or_list "delete $d ($(find "$d" -type f | wc -l) file(s))" rm -rf -- "$d"
    done
}

# The local proxy the old `ccx` command installed (package name claude-proxy).
handle_proxy_dir() {
    local d="$1/.claude-proxy"
    [ -d "$d" ] && [ ! -L "$d" ] || return 0
    if [ -f "$d/package.json" ] && grep -qE '"name"[[:space:]]*:[[:space:]]*"claude-proxy"' "$d/package.json"; then
        do_or_list "delete $d (old ccx proxy, $(du -sh "$d" 2>/dev/null | cut -f1))" rm -rf -- "$d"
    else
        skip "$d is not the ccx proxy package — left alone"
    fi
}

blank_moai_key() {
    local file=$1 tmp
    tmp=$(mktemp) || return 1
    awk '/^[[:space:]]*GLM_API_KEY[[:space:]]*=/ { print "GLM_API_KEY="; next } { print }' "$file" > "$tmp" || { rm -f "$tmp"; return 1; }
    if [ "$(count_lines "$tmp")" -ne "$(count_lines "$file")" ] || ! grep -q '^GLM_API_KEY=$' "$tmp"; then
        rm -f "$tmp"; return 1
    fi
    cat -- "$tmp" > "$file" || { rm -f "$tmp"; return 1; }
    rm -f "$tmp"
}

handle_shims() {
    local dir=$1 f
    [ -d "$dir" ] || return 0
    for f in "$dir"/ccg*.cmd "$dir"/ccf.cmd "$dir"/claude-glm*.cmd; do
        [ -f "$f" ] || continue
        grep -qF "$SHIM_MARK" "$f" && grep -qF ".ps1" "$f" || continue
        do_or_list "delete $f" rm -f -- "$f"
    done
}

scan_windows() {
    local ps_exe=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
    local info win_home ps_profile ps7_profile
    if [ ! -x "$ps_exe" ]; then
        skip "Windows side: powershell.exe not found"
        return 0
    fi
    info=$(timeout 30 "$ps_exe" -NoProfile -Command '[Console]::Write($env:USERPROFILE + "|" + $PROFILE)' < /dev/null 2>/dev/null | tr -d '\r') || info=""
    if [ -z "$info" ] || [ "${info#*|}" = "$info" ]; then
        skip "Windows side: could not read USERPROFILE / \$PROFILE"
        return 0
    fi
    if ! win_home=$(wslpath -u "${info%%|*}") || ! ps_profile=$(wslpath -u "${info#*|}"); then
        skip "Windows side: could not convert the Windows paths"
        return 0
    fi
    ps7_profile="$(dirname "$(dirname "$ps_profile")")/PowerShell/Microsoft.PowerShell_profile.ps1"
    note "== Windows ($win_home)"
    handle_text_file "$ps_profile" "$PS_PATTERN" "PowerShell 5.1 profile" "$PS_MANUAL"
    handle_text_file "$ps7_profile" "$PS_PATTERN" "PowerShell 7 profile" "$PS_MANUAL"
    handle_wrappers "$win_home/.local/bin" ".ps1"
    handle_config_dirs "$win_home"
    handle_proxy_dir "$win_home"
    handle_shims "$win_home/AppData/Local/Microsoft/WindowsApps"
}

scan() {
    note "== WSL / Linux ($HOME)"
    local rc
    for rc in .bashrc .bash_profile .zshrc .profile .kshrc .cshrc; do
        handle_text_file "$HOME/$rc" "$RC_PATTERN" "$HOME/$rc"
    done
    handle_wrappers "$HOME/.local/bin" ""
    handle_config_dirs "$HOME"
    handle_proxy_dir "$HOME"
    local env_glm="$HOME/.moai/.env.glm"
    if [ -f "$env_glm" ] && grep -qE '^[[:space:]]*GLM_API_KEY[[:space:]]*=[[:space:]]*[^[:space:]]' "$env_glm"; then
        do_or_list "blank GLM_API_KEY in $env_glm (no backup, it would keep the key; \`moai glm\` will have no key)" blank_moai_key "$env_glm"
    fi

    if grep -qi microsoft /proc/version 2>/dev/null; then
        if $WINDOWS; then
            scan_windows
        else
            skip "Windows side not checked (--wsl-only)"
        fi
    fi
}

if $APPLY; then
    note "Applying (aliases: $ALIAS_MODE)."
else
    note "Dry run — nothing will change. Re-run with --apply to remove."
fi
scan

if [ "$found" -eq 0 ]; then
    note "Nothing GLM-related found among the places checked."
    [ "${#skipped[@]}" -eq 0 ] || note "${#skipped[@]} item(s) marked skip were not handled and may still hold the key."
    exit 0
fi

if ! $APPLY; then
    note ""
    note "$found item(s) listed. Re-run with --apply to remove them."
    [ "${#skipped[@]}" -eq 0 ] || note "${#skipped[@]} item(s) marked skip will NOT be handled."
    exit 0
fi

note ""
note "Re-scanning..."
APPLY=false
found=0
skipped=()
scan > /dev/null
if [ "$found" -ne 0 ]; then
    note "Check: $found item(s) still present — re-run without --apply to see them."
elif [ "${#skipped[@]}" -eq 0 ]; then
    note "Check: nothing GLM-related is left."
else
    note "Check: every listed item is gone, but ${#skipped[@]} item(s) marked skip were not handled and may still hold the key."
fi
note "Open a new terminal so the removed aliases disappear."
note "The Z.AI key itself is still valid until you revoke it on the Z.AI website."
[ "$failed" -eq 0 ] || { note "$failed step(s) failed."; exit 1; }
