#!/usr/bin/env bash

set -euo pipefail

# ERROR TAG for error messages
ERROR_TAG="ERROR"

# Printing the error to stderr and 
# exiting the script
die() {
    echo "$ERROR_TAG $1" >&2; exit 1;
}

usage() {
    cat >&2 <<EOF
$ERROR_TAG is an incorrect argument.

Usage:
 Custodian 1:
./lab2.sh -1 <evidence_file> <custo1_priv_key> <custo1_output.zip>
Custodian 2:
./lab2.sh -2 <evidence_file> <custo1_output.zip> <custo1_pub_key> <custo2_priv_key> <custo2_output.zip>
Custodian 3:
./lab2.sh -3 <evidence_file> <custo2_output.zip> <custo2_pub_key> <custo3_priv_key> <custo3_output.zip>
EOF
    exit 1
}

# Checking if the required packages are installed.
command -v openssl >/dev/null 2>&1 || die "openssl is required but not installed. Please install openssl and try again."
command -v zip >/dev/null 2>&1 || die "zip is required but not installed. Please install zip and try again."
command -v unzip >/dev/null 2>&1 || die "unzip is required but not installed. Please install unzip and try again."

# Cleaning up the temporary files when they exist.
TMP=()
cleanup() {
    
    rm -f ./tmp_lab2_* 2>/dev/null || true
    
    if (( ${#TMP[@]} )); then
        rm -f "${TMP[@]}" 2>/dev/null|| true
    fi
}

trap cleanup EXIT INT TERM

mktemp_here() {
    local f
    f="$(mktemp "./tmp_lab2_XXXXXX")" || die "mktemp failed"
    TMP+=("$f")
    echo "$f"
}

# making a message file which includes
# hash(evidence) + newline + timestamp
make_message() {
    local evidence="$1"
    local timestamp="$2"
    local out="$3"

    # SHA3-256 of evidence but only keeping the hex
    local h
    h="$(openssl dgst -sha3-256 "$evidence" | awk '{print $NF}')" || die "hash failed"

    {
        echo "$h"
        echo "$timestamp"
    } > "$out"
}

# creating a zip file which contains the timestamp and signature only
make_zip() {
    local outzip="$1"
    local tsfile="$2"
    local sigfile="$3"

    # hardcoding the filenames within the zip file
    local fixed_ts="timestamp.txt"
    local fixed_sig="signature.bin"

    # Preventing overwriting on existing files
    [[ ! -e "$fixed_ts" ]] || die "timestamp.txt already exists in the current directory"
    [[ ! -e "$fixed_sig" ]] || die "signature.bin already exists in the current directory"
    
    # Copying the timestamp and signature files to the current directory with the fixed names, then adding them to the zip file.
    cp "$tsfile" "$fixed_ts"
    cp "$sigfile" "$fixed_sig"

    TMP+=("$fixed_ts" "$fixed_sig")
    
    zip -q "$outzip" "$fixed_ts" "$fixed_sig" || die "zip creation met a failure unfortunately"
}

# Extracting the timestamp and signature from zip into the temp file
extract_zip() {
    local zipfile="$1"
    local out_ts="$2"
    local out_sig="$3"

    [[ -f "$zipfile" ]] || die "Zip file $zipfile does not exist"

    # Listing the contents of the zip file and checking for the required files, then extracting them.
    local list
    list="$(mktemp_here)"
    unzip -Z1 "$zipfile" > "$list" 2>/dev/null || die "unzip listing failed"

    # Counting the number of files in the zip and ensuring it is exactly 2, then checking for the presence of timestamp.txt and signature.bin.
    local count 
    count="$(wc -l < "$list" | tr -d ' ')"
    [[ "$count" = "2" ]] || die "Zip file must contain exactly 2 files, found $count"

    grep -qx "timestamp.txt" "$list" || die "timestamp.txt not found in zip"
    grep -qx "signature.bin" "$list" || die "signature.bin not found in zip"

    # Extracting the files from the zip and writing them to the specified output files.
    unzip -p "$zipfile" timestamp.txt > "$out_ts" || die "extracting timestamp.txt failed"
    unzip -p "$zipfile" signature.bin > "$out_sig" || die "extracting signature.bin failed"

}

# Checking the number of arguments and the role argument, then executing the corresponding block for each custodian role.
[[ $# -ge 1 ]] || usage
role="$1"; shift || true

# Using a case statement to handle the different roles and their specific requirements for arguments and operations.
case "$role" in
    -1)
        # Creating the custodian 1 handoff and signing.
        [[ $# -eq 3 ]] || usage
        evidence="$1";
        priv="$2";
        outzip="$3";

        [[ -f "$evidence" ]] || die "Evidence file $evidence does not exist"
        [[ -f "$priv" ]] || die "Private key file $priv does not exist"

        ts="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
        tsfile="$(mktemp_here)"
        msgfile="$(mktemp_here)"
        sigfile="$(mktemp_here)"

        echo "$ts" > "$tsfile"
        make_message "$evidence" "$ts" "$msgfile"

        openssl dgst -sha3-256 -sign "$priv" -out "$sigfile" "$msgfile" || die "Signing failed"
        make_zip "$outzip" "$tsfile" "$sigfile"
        ;;

    -2)

        # Creating the custodian 2 handoff and signing, but also verifying the custodian 1 signature first.
        [[ $# -eq 5 ]] || usage
        evidence="$1";
        inzip="$2";
        pub="$3";
        priv="$4";
        outzip="$5";

        # Checking the existence of all files before doing any operations.
        [[ -f "$evidence" ]] || die "Evidence file $evidence does not exist"
        [[ -f "$inzip" ]] || die "Zip file $inzip does not exist"
        [[ -f "$pub" ]] || die "Public key file $pub does not exist"
        [[ -f "$priv" ]] || die "Private key file $priv does not exist"

        # Extracting the previous timestamp and signature from the input zip file.
        prev_ts="$(mktemp_here)"
        prev_sig="$(mktemp_here)"
        extract_zip "$inzip" "$prev_ts" "$prev_sig"

        # Verifying the previous signature using the evidence and the previous timestamp
        msg_prev="$(mktemp_here)"
        make_message "$evidence" "$(cat "$prev_ts")" "$msg_prev"

        openssl dgst -sha3-256 -verify "$pub" -signature "$prev_sig" "$msg_prev" >/dev/null 2>&1 \
        || die "Signature verification failed for custodian 1. This is the custodian 2 step"

        # Creating the custodian 2 handoff and signing.
        ts="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
        tsfile="$(mktemp_here)"
        msgfile="$(mktemp_here)"
        sigfile="$(mktemp_here)"

        # Writing the new timestamp, creating the message file, signing it, and creating the output zip file.
        echo "$ts" > "$tsfile"
        make_message "$evidence" "$ts" "$msgfile"
        openssl dgst -sha3-256 -sign "$priv" -out "$sigfile" "$msgfile" || die "Signing failed for custodian 2"
        make_zip "$outzip" "$tsfile" "$sigfile"
        ;;

    -3)

        # Creating the custodian 3 handoff and signing, but also verifying the custodian 2 signature first.
        [[ $# -eq 5 ]] || usage
        evidence="$1";
        inzip="$2";
        pub="$3";
        priv="$4";
        outzip="$5";

        # Checking the existence of all files before doing any operations.
        [[ -f "$evidence" ]] || die "Evidence file $evidence does not exist"
        [[ -f "$inzip" ]] || die "Zip file $inzip does not exist"
        [[ -f "$pub" ]] || die "Public key file $pub does not exist"
        [[ -f "$priv" ]] || die "Private key file $priv does not exist"

        # Extracting the previous timestamp and signature from the input zip file.
        prev_ts="$(mktemp_here)"
        prev_sig="$(mktemp_here)"
        extract_zip "$inzip" "$prev_ts" "$prev_sig"

        # Verifying the previous signature using the evidence and the previous timestamp
        msg_prev="$(mktemp_here)"
        make_message "$evidence" "$(cat "$prev_ts")" "$msg_prev"

        # Verifying the previous signature using the evidence and the previous timestamp
        openssl dgst -sha3-256 -verify "$pub" -signature "$prev_sig" "$msg_prev" >/dev/null 2>&1 \
        || die "Signature verification failed for custodian 2. This is the custodian 3 step"

        # Creating the custodian 3 handoff and signing.
        ts="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
        tsfile="$(mktemp_here)"
        msgfile="$(mktemp_here)"
        sigfile="$(mktemp_here)"

        # Writing the new timestamp, creating the message file, signing it, and creating the output zip file.
        echo "$ts" > "$tsfile"
        make_message "$evidence" "$ts" "$msgfile"
        openssl dgst -sha3-256 -sign "$priv" -out "$sigfile" "$msgfile" || die "Signing failed for custodian 3"
        make_zip "$outzip" "$tsfile" "$sigfile"
        ;;

    *)
        usage
        ;;
esac
