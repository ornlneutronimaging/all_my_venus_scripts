#!/bin/bash
#
# find_run.sh - Given a VENUS run number, report the IPTS that contains it
#               along with the full paths to the raw data (nexus file and
#               raw image folders) and the autoreduce data.
#
# Usage: find_run.sh <run_number>
#

usage() {
    echo "Usage: $(basename "$0") <run_number>"
    echo "  Looks for /SNS/VENUS/<IPTS>/nexus/VENUS_<run_number>.nxs.h5"
    echo "  then reports the raw image folders and autoreduce data for that run."
    exit 1
}

if [ "$#" -ne 1 ]; then
    usage
fi

run_number="$1"

# run number must be a positive integer
if ! [[ "$run_number" =~ ^[0-9]+$ ]]; then
    echo "Error: run number must be a positive integer (got '$run_number')." >&2
    usage
fi

found=0
for nexus_file in /SNS/VENUS/IPTS-*/nexus/VENUS_"${run_number}".nxs.h5; do
    # skip the literal glob if nothing matched
    [ -e "$nexus_file" ] || continue
    found=1

    # extract the IPTS directory name (e.g. IPTS-12345)
    ipts=$(echo "$nexus_file" | sed -E 's#^/SNS/VENUS/(IPTS-[0-9]+)/.*#\1#')
    ipts_dir="/SNS/VENUS/${ipts}"

    echo "IPTS:       $ipts"
    echo "Nexus:      $nexus_file"

    # raw image folders (e.g. images/tpx1/raw/radiography/<meas>/*_Run_<run>_*)
    while IFS= read -r dir; do
        echo "Raw images: $dir"
    done < <(find "$ipts_dir/images" -maxdepth 6 -type d -name "*Run_${run_number}_*" 2>/dev/null | sort)

    # autoreduce image folders
    while IFS= read -r dir; do
        echo "Autoreduce: $dir"
    done < <(find "$ipts_dir/shared/autoreduce/images" -maxdepth 6 -type d -name "*Run_${run_number}_*" 2>/dev/null | sort)

    # autoreduce reduction log
    reduction_log="$ipts_dir/shared/autoreduce/reduction_log/VENUS_${run_number}.nxs.h5.log"
    if [ -e "$reduction_log" ]; then
        echo "Reduce log: $reduction_log"
    fi
done

if [ "$found" -eq 0 ]; then
    echo "Run number $run_number not found in any IPTS." >&2
    exit 2
fi
