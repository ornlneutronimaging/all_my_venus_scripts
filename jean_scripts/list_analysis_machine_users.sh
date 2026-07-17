#!/bin/bash
# Report the users currently connected to the VENUS (bl10-analysis*) and
# MARS (cg1d-analysis*) analysis machines, with session counts and
# full name / email per user.
#
# Options:
#   -J   email j35@ornl.gov with the full status when any machine has more
#        than MAX_USERS users connected at the same time (or is unreachable).
#   -t   email the full report to j35@ornl.gov (test mode).

MAX_USERS=8
HOSTS="bl10-analysis1.sns.gov bl10-analysis2.sns.gov bl10-analysis6.sns.gov cg1d-analysis1.ornl.gov cg1d-analysis2.ornl.gov"
JEAN_EMAIL="j35@ornl.gov"
# Recipients for alert (-J) and test (-t) emails.
EMAIL_RECIPIENTS="${JEAN_EMAIL}"

usage() {
    cat <<EOF
Usage: $(basename "$0") [-J] [-t] [-h]

Report the users currently connected to each analysis machine:
$(for h in $HOSTS; do echo "  - $h"; done)

For each machine: number of unique users, session count per user, and
full name / email (from LDAP) per user.

Options:
  -J          Send an alert email to ${EMAIL_RECIPIENTS} when any machine
              has more than ${MAX_USERS} users connected at the same time,
              or when a machine cannot be reached.
              No email is sent otherwise.
  -t          Test mode: email the full report to ${EMAIL_RECIPIENTS}.
  -h, --help  Show this help message and exit.

Flags can be combined, e.g.  $(basename "$0") -Jt
EOF
}

# Support long "--help" alongside short "-h".
for arg in "$@"; do
    case "$arg" in
        -h|--help) usage; exit 0 ;;
    esac
done

notify_jean=0
test_mode=0
while getopts "Jth" opt; do
    case "$opt" in
        J) notify_jean=1 ;;
        t) test_mode=1   ;;
        h) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done

BAR="========================================================================"

# Look up a user's full name and email from LDAP. Prints "Full Name <email>",
# falling back to whatever pieces are available (and "" if LDAP has nothing).
ldap_contact() {
    local uid="$1" cn mail out
    out=$(ldapsearch -x -LLL "(uid=$uid)" cn mail 2>/dev/null)
    cn=$(printf '%s\n' "$out"   | awk -F': ' '/^cn: /   { print $2; exit }')
    mail=$(printf '%s\n' "$out" | awk -F': ' '/^mail: / { print $2; exit }')
    if [ -n "$cn" ] && [ -n "$mail" ]; then
        printf '%s <%s>' "$cn" "$mail"
    elif [ -n "$cn" ]; then
        printf '%s' "$cn"
    elif [ -n "$mail" ]; then
        printf '%s' "$mail"
    fi
}

# Per-host results, filled by collect().
declare -A HOST_WHO HOST_USERS HOST_STATUS

collect() {
    local host who_out
    for host in $HOSTS; do
        who_out=$(ssh -o BatchMode=yes -o ConnectTimeout=15 "$host" who 2>/dev/null)
        if [ $? -ne 0 ]; then
            HOST_STATUS[$host]="UNREACHABLE"
            HOST_WHO[$host]=""
            HOST_USERS[$host]=0
        else
            HOST_STATUS[$host]="OK"
            HOST_WHO[$host]="$who_out"
            HOST_USERS[$host]=$(printf '%s\n' "$who_out" | awk 'NF {print $1}' | sort -u | grep -c .)
        fi
    done
}

print_host_table() {
    local host="$1"
    local nusers="${HOST_USERS[$host]}"
    local status="${HOST_STATUS[$host]}"
    local flag=""

    [ "$status" != "OK" ]        && flag="   <<< UNREACHABLE"
    [ "$nusers" -gt "$MAX_USERS" ] && flag="   <<< OVER LIMIT (max ${MAX_USERS})"

    echo
    echo "$BAR"
    printf "  %s   ---   %d unique user(s) connected%s\n" "$host" "$nusers" "$flag"
    echo "$BAR"

    if [ "$status" != "OK" ]; then
        echo "  (could not reach host via ssh)"
        return
    fi
    if [ "$nusers" -eq 0 ]; then
        echo "  (none)"
        return
    fi

    printf '  %-12s %-9s %s\n' "USER" "SESSIONS" "CONTACT"
    printf '  %-12s %-9s %s\n' "----" "--------" "-------"
    printf '%s\n' "${HOST_WHO[$host]}" \
        | awk 'NF {print $1}' | sort | uniq -c | sort -rn \
        | while read -r count user; do
            [ -z "$user" ] && continue
            contact=$(ldap_contact "$user")
            printf "  %-12s %-9s %s\n" "$user" "$count" "${contact:--}"
        done
}

render_report() {
    echo "Analysis machine user report   ---   $(date '+%Y-%m-%d %H:%M') (run from $(hostname))"
    echo "Alert threshold: more than ${MAX_USERS} unique users on a machine."
    local host
    for host in $HOSTS; do
        print_host_table "$host"
    done
    echo
    echo "$BAR"
    echo "  SUMMARY"
    echo "$BAR"
    for host in $HOSTS; do
        if [ "${HOST_STATUS[$host]}" != "OK" ]; then
            printf "  %-28s UNREACHABLE\n" "$host"
        else
            printf "  %-28s %d user(s)\n" "$host" "${HOST_USERS[$host]}"
        fi
    done
}

collect
report=$(render_report)
echo "$report"

# Alert triggers for -J
triggers=()
for host in $HOSTS; do
    if [ "${HOST_STATUS[$host]}" != "OK" ]; then
        triggers+=("$host unreachable")
    elif [ "${HOST_USERS[$host]}" -gt "$MAX_USERS" ]; then
        triggers+=("$host has ${HOST_USERS[$host]} users (max ${MAX_USERS})")
    fi
done

if [ "$notify_jean" -eq 1 ] && [ ${#triggers[@]} -gt 0 ]; then
    trigger_summary=$(IFS='; '; echo "${triggers[*]}")
    subject="[ANALYSIS MACHINES] alert — ${trigger_summary}"
    {
        echo "Analysis machine alert triggered on $(hostname) at $(date '+%Y-%m-%d %H:%M')."
        echo
        for t in "${triggers[@]}"; do echo "  - $t"; done
        echo
        echo "$report"
    } | mail -s "$subject" $EMAIL_RECIPIENTS
    echo
    echo "Alert email sent to $EMAIL_RECIPIENTS (${#triggers[@]} trigger(s): ${trigger_summary})."
fi

if [ "$test_mode" -eq 1 ]; then
    subject="[ANALYSIS MACHINES] test report — $(date '+%Y-%m-%d %H:%M')"
    echo "$report" | mail -s "$subject" $EMAIL_RECIPIENTS
    echo
    echo "Test report emailed to $EMAIL_RECIPIENTS."
fi
