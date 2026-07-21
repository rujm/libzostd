#!/bin/sh
##############################################################################
#                                                                            #
# Copyright 2025 jam-ware                                                    #
#                                                                            #
#  Licensed under the Apache License, Version 2.0 (the "License");           #
#  you may not use this file except in compliance with the License.          #
#  You may obtain a copy of the License at                                   #
#                                                                            #
#     http://www.apache.org/licenses/LICENSE-2.0                             #
#                                                                            #
#  Unless required by applicable law or agreed to in writing,                #
#  software distributed under the License is distributed on an               #
#  "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND,              #
#  either express or implied. See the License for the specific               #
#  language governing permissions and limitations under the                  #
#  License.                                                                  #
#                                                                            #
#----------------------------------------------------------------------------#
# Disclaimer of Warranties:                                                  #
#                                                                            #
#   The following enclosed code is NOT officially provided by                #
#   IBM Corporation nor any subsidiary, and provides no warranty.            #
#   This sample code is not part of any standard IBM product and             #
#   is provided to you solely for the purpose of assisting you in            #
#   the development of your applications on IBM platforms.                   #
#   The code is provided "AS IS", without warranty of any kind.              #
#   IBM shall not be liable for any damages arising out of your              #
#   use of the sample code, even if they have been advised of                #
#   the possibility of such damages.                                         #
#                                                                            #
##############################################################################
#                                                                            #
# Program: copy-lib2pds                                    Date: 2025-06-23  #
# Version: 1.0.0                                                             #
# File: copy-lib2pds.sh                                                      #
# Author: jam-ware (devops@jam-ware.com)                                     #
#                                                                            #
# Purpose: Copies libzostd library files (libzostd.rexx, global_vars.rexx,   #
#   zosargp.rexx, zoscore.rexx) from the repository into a z/OS PDS as       #
#   members LIBZOSTD, GLBLVARS, ZOSARGP, and ZOSCORE respectively. Uses      #
#   dcp (ZOAU) when available, falls back to the standard cp //DSN USS       #
#   syntax for z/OS if dcp is not installed.                                 #
#                                                                            #
# Usage Examples:                                                            #
#   ./copy-lib2pds.sh --help                                                 #
#   ./copy-lib2pds.sh -v 'IBMUSER.PROJECT1.REXX'                             #
#   ./copy-lib2pds.sh --dry-run 'IBMUSER.PROJECT1.REXX'                      #
#                                                                            #
# z/OS USS Notes (read before you assume this behaves like Linux/Unix):      #
#   - The default z/OS USS shell is IBM's own /bin/sh, which is POSIX-ish    #
#     but NOT bash and NOT GNU coreutils underneath - options/flags that     #
#     "always work" on Linux (e.g. some `find`/`sed` GNU extensions) may     #
#     not exist here. Stick to plain POSIX `[ ]`, avoid bash-only syntax.    #
#   - z/OS USS files carry an explicit tag identifying their encoding        #
#     (e.g. ISO8859-1, IBM-1047/EBCDIC, or "untagged" binary). Copying a     #
#     file does not automatically preserve or assign a correct tag -         #
#     see the `chtag` calls in process_file() below for the idiomatic way    #
#     to check/set it.                                                       #
#   - This script assumes it is running IN USS (a shell session), not in     #
#     TSO/ISPF or as JCL batch - validate_zos_environment() checks that      #
#     assumption on startup and exits cleanly if it's wrong, rather than     #
#     failing confusingly partway through.                                   #
#                                                                            #
# Compatibility: z/OS USS `/bin/sh`. Avoid bash-only syntax (`[[ ]]`,        #
#   arrays) - everything below sticks to POSIX `[ ]` for that reason.        #
#                                                                            #
##############################################################################

# ----------------------------------------------------------------------------
# GLOBAL CONFIGURATION
# ----------------------------------------------------------------------------
SCRIPT_NAME="$(basename "$0")"
VERSION="1.0.0"

DEBUG="false"
VERBOSE="false"
DRY_RUN="false"
FORCE="false"

TARGET_DS=""

# The file tag to apply to output files in process_file()'s example
# chtag call. ISO8859-1 is a reasonable default for ASCII-ish USS text
# files; change this (or remove the tagging logic entirely) to match
# whatever encoding your actual files are in.
DEFAULT_FILE_TAG="ISO8859-1"

# ----------------------------------------------------------------------------
# OUTPUT / LOGGING HELPERS
# ----------------------------------------------------------------------------
usage() {
    cat << EOF
Usage: $SCRIPT_NAME [OPTIONS] TARGET_DS

$SCRIPT_NAME - Helper script for copying libzostd library files to a data set.

ARGUMENTS:
    TARGET_DS       Target data set name to copy into (e.g. 'IBMUSER.PROJECT1')

OPTIONS:
    -f, --force            Force operation without confirmation
    -n, --dry-run          Show what would be done without making changes
    -v, --verbose          Enable verbose output
    -d, --debug            Enable debug output
    -h, --help             Show this help message
    --version              Show version information

EXAMPLES:
    $SCRIPT_NAME 'IBMUSER.PROJECT1'       # Basic processing
    $SCRIPT_NAME -f 'MYHLQ.CODE.REXX'     # Force/overwrite copy
    $SCRIPT_NAME -v 'DS1.LIBRARY.REXX'    # Verbose output

ENVIRONMENT VARIABLES:
    SCRIPT_DEBUG=1         Enable debug mode (same effect as -d)
    SCRIPT_VERBOSE=1       Enable verbose mode (same effect as -v)

EXIT CODES:
    0    Success
    1    General error
    2    Invalid arguments
    3    File/directory not found
    4    Permission denied
    5    Not running in a z/OS USS environment

EOF
}

version() {
    echo "$SCRIPT_NAME version $VERSION"
}

error_exit() {
    exit_code="${2:-1}"
    echo "error: $1" >&2
    exit "$exit_code"
}

error() {
    echo "error: $1" >&2
}

warning() {
    echo "warning: $1" >&2
}

info() {
    if [ "$VERBOSE" = "true" ]; then
        echo "$1"
    fi
}

debug() {
    if [ "$DEBUG" = "true" ]; then
        echo "_> Debug: $1" >&2
    fi
}

# ----------------------------------------------------------------------------
# VALIDATION
# ----------------------------------------------------------------------------

# Confirm we are actually running under z/OS USS before doing anything else.
# `uname -s` reports "OS/390" on every z/OS release (the name is a historical
# holdover and does NOT mean this only works on the old OS/390 product) -
# checking it here turns "this script behaves strangely on a non-z/OS box"
# into a clear, immediate, documented error instead.
validate_zos_environment() {
    debug "Validating z/OS USS environment"

    os_name="$(uname -s 2>/dev/null)"
    if [ "$os_name" != "OS/390" ]; then
        error_exit "This script is intended to run under z/OS USS (got uname -s = '$os_name')" 5
    fi

    debug "Confirmed running under z/OS USS"
}

validate_environment() {
    debug "Validating environment"

    validate_zos_environment

    required_commands="chtag cp"
    for cmd in $required_commands; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            error_exit "command not found: '$cmd'" 127
        fi
    done

    if [ -n "$SCRIPT_DEBUG" ] && [ "$SCRIPT_DEBUG" != "0" ]; then
        DEBUG="true"
        debug "Debug mode enabled via environment variable"
    fi

    if [ -n "$SCRIPT_VERBOSE" ] && [ "$SCRIPT_VERBOSE" != "0" ]; then
        VERBOSE="true"
        info "Verbose mode enabled via environment variable"
    fi
}

validate_arguments() {
    debug "Validating arguments..."

    if [ -z "$TARGET_DS" ]; then
        error_exit "A target data set name is required. Use -h for help." 2
    fi

    debug "attempting to check for python3, to test data set existence..."

    if command -v python3 >/dev/null 2>&1; then
        ds_test=$(python3 << EOF
import zoautil_py
from zoautil_py import datasets
print(zoautil_py.datasets.exists('$TARGET_DS'))
EOF
)
        if [ "$ds_test" = "True" ]; then
            debug "Validated target data set exists: $TARGET_DS"
        else
            error_exit "The target data set $TARGET_DS does not exist, please allocate the data set and try again." 3
        fi
    fi
}

# ----------------------------------------------------------------------------
# CORE PROCESSING
# ----------------------------------------------------------------------------
copy2ds() {
    if [ -z "$1" ]; then
        error "missing required input: target dataset name"
        return 1
    else
        TO_DATASET="$1"
    fi

    # Determine location, the user should be running this script directly
    # from within the repository scripts/ directory for simplicity
    cwd=$(basename "$(pwd)")
    if [ "$cwd" != "scripts" ]; then
        error "invalid current working directory: this script should be executed directly from within the 'libzostd/scripts' repository directory."
        return 1
    fi

    repo_path=$(pwd | awk -F'/scripts' '{ print $1 }')

    # Dry-run: print the operations that would be performed and return early
    if [ "$DRY_RUN" = "true" ]; then
        echo "Would copy files to dataset: $TO_DATASET"
        if command -v dcp >/dev/null 2>&1; then
            echo "  dcp $repo_path/libzostd.rexx $TO_DATASET(LIBZOSTD)"
            echo "  dcp $repo_path/lib/global_vars.rexx $TO_DATASET(GLBLVARS)"
            echo "  dcp $repo_path/lib/zosargp.rexx $TO_DATASET(ZOSARGP)"
            echo "  dcp $repo_path/lib/zoscore.rexx $TO_DATASET(ZOSCORE)"
        else
            echo "  cp $repo_path/libzostd.rexx //'$TO_DATASET(LIBZOSTD)'"
            echo "  cp $repo_path/lib/global_vars.rexx //'$TO_DATASET(GLBLVARS)'"
            echo "  cp $repo_path/lib/zosargp.rexx //'$TO_DATASET(ZOSARGP)'"
            echo "  cp $repo_path/lib/zoscore.rexx //'$TO_DATASET(ZOSCORE)'"
        fi
        return 0
    fi

    if [ -d "$repo_path" ]; then
        # Attempt to use the modernized z/OS copy wrapper first
        if command -v dcp >/dev/null 2>&1; then
            dcp "$repo_path/libzostd.rexx" "$TO_DATASET(LIBZOSTD)" || \
                { error "failed to copy file: libzostd"; return 1; }
            dcp "$repo_path/lib/global_vars.rexx" "$TO_DATASET(GLBLVARS)" || \
                { error "failed to copy file: global_vars"; return 1; }
            dcp "$repo_path/lib/zosargp.rexx" "$TO_DATASET(ZOSARGP)" || \
                { error "failed to copy file: zosargp"; return 1; }
            dcp "$repo_path/lib/zoscore.rexx" "$TO_DATASET(ZOSCORE)" || \
                { error "failed to copy file: zoscore"; return 1; }
        else
            # Copy files to datasets using the legacy method supported by z/OS
            cp "$repo_path/libzostd.rexx" "//'$TO_DATASET(LIBZOSTD)'" || \
                { error "failed to copy libzostd"; return 1; }
            cp "$repo_path/lib/global_vars.rexx" "//'$TO_DATASET(GLBLVARS)'" || \
                { error "failed to copy file: global_vars"; return 1; }
            cp "$repo_path/lib/zosargp.rexx" "//'$TO_DATASET(ZOSARGP)'" || \
                { error "failed to copy file: zosargp"; return 1; }
            cp "$repo_path/lib/zoscore.rexx" "//'$TO_DATASET(ZOSCORE)'" || \
                { error "failed to copy file: zoscore"; return 1; }
        fi
    fi

    return 0
}

# ----------------------------------------------------------------------------
# CLEANUP
# ----------------------------------------------------------------------------
cleanup() {
    debug "Performing cleanup..."
    # Add any cleanup logic here.
}

# ----------------------------------------------------------------------------
# MAIN
# ----------------------------------------------------------------------------
main() {
    trap cleanup EXIT INT TERM

    validate_environment

    while [ $# -gt 0 ]; do
        case "$1" in
            -f|--force)
                FORCE="true"
                shift
                ;;
            -n|--dry-run)
                DRY_RUN="true"
                shift
                ;;
            -v|--verbose)
                VERBOSE="true"
                shift
                ;;
            -d|--debug)
                DEBUG="true"
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            --version)
                version
                exit 0
                ;;
            -*)
                error_exit "Unknown option: $1. Use -h for help." 2
                ;;
            *)
                if [ -z "$TARGET_DS" ]; then
                    TARGET_DS="$1"
                else
                    error_exit "Too many arguments. Use -h for help." 2
                fi
                shift
                ;;
        esac
    done

    validate_arguments

    if [ "$DEBUG" = "true" ]; then
        echo "Script Configuration:"
        echo "  Copy to dataset:  $TARGET_DS"
        echo "  Force:            $FORCE"
        echo "  Dry Run:          $DRY_RUN"
        echo "  Verbose:          $VERBOSE"
        echo "  Debug:            $DEBUG"
        echo ""
    fi

    copy2ds "$TARGET_DS" || error_exit "copy operation failed, see errors above."

    if [ "$DRY_RUN" = "true" ]; then
        echo ""
        echo "Dry run completed. Use without -n to perform actual operations."
    fi
}

main "$@" && echo "finished successfully."
