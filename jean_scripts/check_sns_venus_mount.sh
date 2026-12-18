#!/usr/bin/env bash
# Daily check that /SNS/VENUS and /HFIR/CG1D are mounted and readable on
# every imaging analysis machine. Sends an email only when something is wrong (a mount
# missing or hung, or a machine that cannot be reached to check), so a
# silent run means all is well.
#
# Usage:
#   check_sns_venus_mount.sh             # check, email only on problems
#   check_sns_venus_mount.sh --always    # check, email the report in any case
#   check_sns_venus_mount.sh --no-mail   # check, print the report, no email
#
# Installed in the j35 crontab on bl10-analysis6 (06:00 every day):
#   MAILTO=j35@ornl.gov
#   0 6 * * * timeout 600 /SNS/VENUS/shared/software/git/all_my_venus_scripts/jean_scripts/check_sns_venus_mount.sh || { rc=$?; [ "$rc" -le 12 ] || echo "check_sns_venus_mount.sh could not run on $(hostname) (exit $rc): is /SNS/VENUS mounted here?"; }
# The `|| { ... }` matters: the script lives on /SNS/VENUS itself, so if the
# mount is gone on the machine running cron the script cannot start (exit 126,
# 127 or 124 on timeout), and that echo, mailed by cron through MAILTO, is the
# alert. Exit codes up to 12 (6 hosts x 2 mounts) are the script's own count of
# failing mounts, which it has already emailed about itself.
#
# Each host is probed over SSH (key-based, BatchMode) with a hard timeout, and
# the probe lists one directory per mount (PROBE_DIRS): a hung NFS/GPFS mount
# blocks the listing and trips the timeout, which counts as a failure too.
set -u

HOSTS=(
    bl10-analysis1.sns.gov
    bl10-analysis2.sns.gov
    bl10-analysis6.sns.gov
    cg1d-analysis1.ornl.gov
    cg1d-analysis2.ornl.gov
    cg1d-analysis3.ornl.gov
)
EMAIL="j35@ornl.gov"
PROBE_DIRS=(
    /SNS/VENUS/shared/software/bin
    /HFIR/CG1D
)
SSH_TIMEOUT=60      # whole ssh round trip per host, seconds
PROBE_TIMEOUT=30    # the directory listing on the remote host, seconds
LOG_DIR="$HOME/.cache/check_sns_venus_mount"
LOG_FILE="$LOG_DIR/last_run.log"

mail_mode="on-failure"
case "${1:-}" in
    --always)  mail_mode="always" ;;
    --no-mail) mail_mode="never" ;;
    "") ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
esac

# Remote probe, one verdict line per path ("VERDICT|path|detail"): findmnt
# tells what backs the path, the listing proves it answers. Exits non-zero if
# any path failed.
remote_probe='
bad=0
for d in '"${PROBE_DIRS[*]}"'; do
    if [ ! -d "$d" ]; then
        echo "MISSING|$d|does not exist"
        bad=1
    elif ! timeout '"$PROBE_TIMEOUT"' ls "$d" >/dev/null 2>&1; then
        echo "HUNG|$d|listing did not answer within '"$PROBE_TIMEOUT"'s"
        bad=1
    else
        echo "OK|$d|$(findmnt -T "$d" -n -o SOURCE,FSTYPE 2>/dev/null || echo mounted)"
    fi
done
exit $bad
'

declare -a lines
failures=0
for host in "${HOSTS[@]}"; do
    out=$(timeout "$SSH_TIMEOUT" ssh \
            -i "$HOME/.ssh/id_ed25519_mountcheck" \
            -o IdentitiesOnly=yes \
            -o BatchMode=yes \
            -o ConnectTimeout=15 \
            -o LogLevel=ERROR \
            "$host" "$remote_probe" 2>&1)
    rc=$?
    short=${host%%.*}
    # The probe's verdicts are the "VERDICT|path|detail" lines; ssh may print
    # warnings before them (e.g. a changed host key), which still lets
    # key-based login through but must not hide the verdicts.
    note=""
    if echo "$out" | grep -q 'REMOTE HOST IDENTIFICATION HAS CHANGED'; then
        note=" [host key changed: run ssh-keygen -R $host]"
    fi
    verdicts=$(echo "$out" | grep -E '^(OK|MISSING|HUNG)\|')
    if [ -z "$verdicts" ]; then
        # No verdict at all: the ssh itself failed or hung.
        failures=$((failures + 1))
        if [ "$rc" -eq 124 ]; then
            reason="UNREACHABLE/HUNG: no answer within ${SSH_TIMEOUT}s"
        elif [ "$rc" -eq 255 ]; then
            reason="UNREACHABLE: ssh failed - $(echo "$out" | grep -v '^$' | tail -1)"
        else
            reason=$(echo "$out" | grep -v '^$' | tail -1)
            [ -z "$reason" ] && reason="FAILED: exit code $rc"
        fi
        lines+=("$(printf '%-16s %-12s %s%s' "$short" "(all)" "$reason" "$note")")
        continue
    fi
    while IFS='|' read -r verdict path detail; do
        [ "$verdict" = OK ] || failures=$((failures + 1))
        # Show the mount, not the probe directory under it.
        label=$path
        case "$path" in /SNS/VENUS/*) label=/SNS/VENUS ;; /HFIR/CG1D/*) label=/HFIR/CG1D ;; esac
        lines+=("$(printf '%-16s %-12s %s: %s%s' "$short" "$label" "$verdict" "$detail" "$note")")
        note=""
    done <<< "$verdicts"
done

report="Mount check from $(hostname -s) on $(date '+%Y-%m-%d %H:%M %Z')
Probed: ${PROBE_DIRS[*]} on ${#HOSTS[@]} machine(s), $failures problem(s)

$(printf '%s\n' "${lines[@]}")
"

mkdir -p "$LOG_DIR" 2>/dev/null
printf '%s\n' "$report" > "$LOG_FILE" 2>/dev/null

if [ "$mail_mode" = "never" ]; then
    printf '%s\n' "$report"
elif [ "$failures" -gt 0 ] || [ "$mail_mode" = "always" ]; then
    if [ "$failures" -gt 0 ]; then
        subject="[VENUS] mount PROBLEM: $failures failing mount(s) across the analysis machines"
    else
        subject="[VENUS] mount check: /SNS/VENUS and /HFIR/CG1D OK on all ${#HOSTS[@]} machines"
    fi
    printf '%s\n' "$report" | mail -s "$subject" "$EMAIL"
fi

exit "$failures"
