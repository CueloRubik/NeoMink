#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <new-results-directory>" >&2
    exit 2
fi

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ ! -x "$root/build/neomink" ]]; then
    echo "The verification suite requires an existing build/neomink executable." >&2
    exit 6
fi

mkdir -- "$1"
results="$(cd -- "$1" && pwd)"
cd -- "$root"
summary="$results/summary.tsv"
printf 'check\tstatus\texit_code\n' > "$summary"
failed=0
check_status=0

record() {
    printf '%s\t%s\t%s\n' "$1" "$2" "$3" | tee -a "$summary"
}

run_check() {
    local name="$1" status=0
    shift
    if [[ "${NEOMINK_TEST_TRACE:-0}" == 1 ]]; then
        bash -x "$@" > "$results/$name.log" 2>&1 || status=$?
    else
        "$@" > "$results/$name.log" 2>&1 || status=$?
    fi
    check_status="$status"
    case "$status" in
        0) record "$name" passed 0 ;;
        130|143)
            record "$name" interrupted "$status"
            exit "$status"
            ;;
        *)
            record "$name" failed "$status"
            failed=1
            ;;
    esac
}

for suite in home integration audio app sdk bundle; do
    run_check "$suite" "./tests/$suite.sh"
done

run_check isolation-bundle ./scripts/bundle-linux.sh "$results/NeoMink"
if [[ "$check_status" -eq 0 ]]; then
    run_check isolation ./tests/isolation.sh "$results/NeoMink"
else
    record isolation blocked -
    failed=1
fi

exit "$failed"
