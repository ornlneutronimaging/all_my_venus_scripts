#!/bin/bash
#
# who_is_connected.sh - show who is currently logged in to a machine
#
# Usage: ./who_is_connected.sh              -> check this machine
#        ./who_is_connected.sh <hostname>   -> check a remote machine (via ssh)
#
# Examples:
#        ./who_is_connected.sh bl10-analysis1
#        ./who_is_connected.sh bl10-analysis2.sns.gov

report() {
    echo "Host: $(hostname)"
    echo "Date: $(date)"
    echo
    echo "=== Users currently logged in ==="
    w
    echo
    echo "=== Unique users (with session count) ==="
    who | awk '{print $1}' | sort | uniq -c | sort -rn
    echo
    echo "=== User details ==="
    printf "%-10s %-35s %s\n" "LOGIN" "FULL NAME" "EMAIL"
    for u in $(who | awk '{print $1}' | sort -u); do
        fullname=$(getent passwd "$u" | cut -d: -f5)
        email=$(ldapsearch -x -LLL "(uid=$u)" mail 2>/dev/null | awk '/^mail:/ {print $2}')
        printf "%-10s %-35s %s\n" "$u" "${fullname:-?}" "${email:--}"
    done
    echo
    echo "Total sessions: $(who | wc -l)"
    echo "Unique users  : $(who | awk '{print $1}' | sort -u | wc -l)"
}

if [ $# -eq 0 ]; then
    report
else
    host="$1"
    echo "Connecting to ${host} ..."
    echo
    ssh -o ConnectTimeout=10 "${host}" "$(declare -f report); report"
fi
