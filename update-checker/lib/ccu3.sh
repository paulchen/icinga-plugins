#!/bin/bash

set -euo pipefail

CCU_HOST="ccu3-webui"
CCU_USER="root"
CCU_URL="http://${CCU_HOST}"
ADDON_DIR="/usr/local/etc/config/rc.d"

die() {
    echo "Error: $*" >&2
    exit 1
}

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 <addon> <installed|available>" >&2
    exit 2
fi

addon="$1"
mode="$2"

if [[ ! "$addon" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]]; then
    die "Invalid addon name: $addon"
fi

if [[ "$mode" != "installed" && "$mode" != "available" ]]; then
    die "Invalid mode: $mode (expected installed or available)"
fi

addon_path="${ADDON_DIR}/${addon}"

# Retrieve addon information via SSH.
info=$(ssh \
    -o BatchMode=yes \
    -o ConnectTimeout=10 \
    -o ServerAliveInterval=10 \
    -o ServerAliveCountMax=2 \
    "${CCU_USER}@${CCU_HOST}" \
    "if [ ! -x '${addon_path}' ]; then
        echo 'Addon script not found or not executable: ${addon_path}' >&2
        exit 1
    fi
    '${addon_path}' info") \
    || die "Failed to retrieve information for addon '$addon'"

# Extract a field from the addon information.
get_field() {
    awk -v key="$1" '
        index($0, key ":") == 1 {
            sub(/^[^:]+:[[:space:]]*/, "")
            sub(/[[:space:]]+$/, "")
            print
        }
    ' <<< "$info"
}

# Determine the installed version.
installed=$(get_field "Version")

if [[ -z "$installed" || "$installed" == *$'\n'* ]]; then
    die "Missing or ambiguous installed version for addon '$addon'"
fi

if [[ "$mode" == "installed" ]]; then
    printf '%s\n' "$installed"
    exit 0
fi

# Determine the update URL.
update_url=$(get_field "Update")

if [[ -z "$update_url" ]]; then
    die "No update URL defined for addon '$addon'"
fi

case "$update_url" in
    http://*|https://*)
        ;;
    //*)
        update_url="${CCU_URL%%:*}:${update_url}"
        ;;
    /*)
        update_url="${CCU_URL}${update_url}"
        ;;
    *)
        die "Unsupported update URL: $update_url"
        ;;
esac

# Retrieve the latest available version.
available=$(curl -fsSL \
    --globoff \
    --proto '=http,https' \
    --proto-redir '=http,https' \
    --connect-timeout 10 \
    --max-time 60 \
    --get \
    --data-urlencode "cmd=check_version" \
    --data-urlencode "version=${installed}" \
    -- "$update_url") \
    || die "Failed to retrieve available version for addon '$addon'"

# Remove leading and trailing whitespace.
available=$(printf '%s\n' "$available" |
    sed 's/^[[:space:]]*//; s/[[:space:]]*$//')

if [[ -z "$available" || "${available,,}" == "n/a" ]]; then
    die "No available version returned for addon '$addon'"
fi

# Validate the version to reject unexpected responses (e.g. HTML).
if [[ ! "$available" =~ ^[vV]?[0-9][a-zA-Z0-9.+_~-]*$ ]]; then
    die "Invalid version returned for addon '$addon': $available"
fi

printf '%s\n' "$available"

