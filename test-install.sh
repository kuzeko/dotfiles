#!/bin/bash
# Installs the dotfiles into a throwaway home, then checks that a login shell
# starts without errors, that PATH holds no duplicates, in a nested shell
# too, and that a login shell started with the system directories first, as
# macOS's path_helper leaves them, ends with the same PATH order. Then
# checks that make refuses a home whose directories it links into resolve
# into the clone.
# Extra arguments go to make, e.g. ./test-install.sh PROFILE=desktop
set -e
set -o pipefail

home=$(mktemp -d)
make dotfiles HOME="${home}" "$@"

# The second argument is the PATH the shell starts with.
login_shell() {
	env -i HOME="${home}" TERM=xterm-256color PATH="${2:-/usr/bin:/bin}" USER="$(id -un)" \
		bash -l -i -c "$1" 2> "${home}/stderr"
	if grep -E 'command not found|syntax error|unbound variable|bad substitution|No such file or directory' "${home}/stderr"; then
		echo "the login shell printed errors" >&2
		exit 1
	fi
}

# Written to a file because the shell may also print warnings on stdout.
duplicates="tr ':' '\\n' <<< \"\$PATH\" | sort | uniq -d >> ${home}/dups"
login_shell "${duplicates}"
login_shell "bash -l -i -c \"${duplicates}\" 2>/dev/null"
if [[ -s "${home}/dups" ]]; then
	echo "PATH has duplicate entries:" >&2
	cat "${home}/dups" >&2
	exit 1
fi

login_shell "printf '%s\\n' \"\$PATH\" > ${home}/path"
first=$(< "${home}/path")
rest=":${first}:"
rest=${rest//:\/usr\/bin:/:}
rest=${rest//:\/bin:/:}
rest=${rest#:}
login_shell "printf '%s\\n' \"\$PATH\" > ${home}/path" "/usr/bin:/bin:${rest%:}"
if [[ "$(< "${home}/path")" != "${first}" ]]; then
	echo "PATH order differs when the system directories come first:" >&2
	echo "  first shell: ${first}" >&2
	echo "  reordered:   $(< "${home}/path")" >&2
	exit 1
fi
echo "login shell OK"

# A home directory make links into may be a link into the clone, left by an
# older install. make must then stop, naming it, and write nothing there.
target=$(cd "$(mktemp -d "${PWD}/.test-link-target.XXXXXX")" && pwd -P)
trap 'rm -rf "${target}"' EXIT
# $1: the make target; $2: the home path linked to the clone; $3: the home
# directory the refusal must name.
link_guard() {
	local h
	h=$(mktemp -d)
	mkdir -p "$(dirname "${h}/$2")"
	ln -s "${target}" "${h}/$2"
	if make "$1" HOME="${h}" PROFILE=desktop > "${h}/out" 2>&1; then
		echo "make $1 went ahead with ~/$2 linked into the clone" >&2
		exit 1
	fi
	if ! grep -qxF "${h}/$3 is inside this repository: ${h}/$2 resolves to ${target}." "${h}/out"; then
		echo "make $1 failed with ~/$2 linked into the clone, but not with the expected message:" >&2
		cat "${h}/out" >&2
		exit 1
	fi
	if [[ -n "$(ls -A "${target}")" ]]; then
		echo "make $1 wrote into the clone through ~/$2:" >&2
		ls -A "${target}" >&2
		exit 1
	fi
}
link_guard dotfiles .config .config
link_guard dotfiles .gnupg .gnupg
link_guard dotfiles .local/share .local/share
link_guard dotfiles .local/bin .local/bin
link_guard dotfiles .local .local/share
link_guard bin .local/bin .local/bin
echo "link guard OK"
