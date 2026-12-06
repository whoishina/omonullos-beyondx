#!/bin/sh
# Check that a kernel .config has every symbol of kernel/beyondx/docker.syms
# built in (=y). olddefconfig silently drops a symbol whose dependencies are
# off, so build-boot.sh --docker runs this on the final .config.
#
#   kernel/test-docker-config.sh .config [docker.syms]
#   kernel/test-docker-config.sh --self-test
#
# Added for beyondx, December 2026.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)

check() {
	config=$1 syms=$2
	[ -f "$config" ] || { echo "FAIL: no config $config" >&2; return 2; }
	[ -f "$syms" ] || { echo "FAIL: no symbol list $syms" >&2; return 2; }
	missing=0 count=0
	for sym in $(grep -vE '^\s*(#|$)' "$syms"); do
		count=$((count + 1))
		if ! grep -qx "CONFIG_$sym=y" "$config"; then
			line=$(grep -E "^(# )?CONFIG_$sym[ =]" "$config" || echo "absent")
			echo "FAIL: $sym: $line"
			missing=$((missing + 1))
		fi
	done
	[ "$count" -gt 0 ] || { echo "FAIL: empty symbol list $syms" >&2; return 2; }
	[ "$missing" -eq 0 ] || return 1
	echo "PASS: $count docker symbols built in"
}

self_test() {
	t=$(mktemp -d)
	trap 'rm -rf "$t"' EXIT
	printf 'A\n# comment\n\nB\n' > "$t/syms"
	# happy path: every symbol =y
	printf 'CONFIG_A=y\nCONFIG_B=y\n' > "$t/ok"
	check "$t/ok" "$t/syms" >/dev/null || { echo "self-test: happy path failed"; return 1; }
	# error: one symbol a module (not built by build-boot.sh), one not set
	printf 'CONFIG_A=m\n# CONFIG_B is not set\n' > "$t/bad"
	if check "$t/bad" "$t/syms" >/dev/null; then echo "self-test: =m/unset accepted"; return 1; fi
	# edge: a longer symbol with the same prefix must not count
	printf 'CONFIG_AB=y\nCONFIG_B=y\n' > "$t/prefix"
	if check "$t/prefix" "$t/syms" >/dev/null; then echo "self-test: prefix match accepted"; return 1; fi
	# edge: an empty symbol list is an error, not a pass
	: > "$t/empty"
	if check "$t/ok" "$t/empty" >/dev/null 2>&1; then echo "self-test: empty list accepted"; return 1; fi
	echo "PASS: self-test"
}

case "${1:-}" in
--self-test) self_test ;;
'') echo "usage: $0 .config [docker.syms] | --self-test" >&2; exit 2 ;;
*) check "$1" "${2:-$HERE/beyondx/docker.syms}" ;;
esac
