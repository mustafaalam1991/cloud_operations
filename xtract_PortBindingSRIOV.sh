#!/usr/bin/env bash

# Extract Neutron SR-IOV port and binding information for a compute host.
#
# Usage:
#   ./xtract_PortBindingSRIOV.sh <compute-hostname>
#
# Requirements:
#   - neutron CLI and jq
#   - OpenStack credentials from a readable ./overcloudrc file, or an already
#     configured OpenStack environment (OS_CLOUD or OS_AUTH_URL)
#
# The script finds Nuage switchports associated with the host, resolves their
# bound Neutron ports, and prints one table row per unique port. Diagnostics
# are written to stderr; the table and retrieval summary are written to stdout.
# The binding profile and VIF details are shown as JSON when Neutron returns
# structured values. Control characters in values are replaced with spaces so
# each port stays on one line.
#
# Exit status:
#   0   Report completed (individual port lookup failures are summarized)
#   1   Credentials, switchport discovery, or binding lookup failed
#   64  Incorrect number of arguments
#   127 A required command is unavailable

set -Eeuo pipefail

readonly usage="Usage: $0 <compute-hostname>

Find SR-IOV Neutron ports bound through Nuage switchports on a compute host.
Requires neutron, jq, and an OpenStack environment or a readable ./overcloudrc."

if [[ $# -ne 1 ]]; then
    printf '%s\n' "$usage" >&2
    exit 64
fi

readonly sriov_compute="$1"

for command_name in neutron jq; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        printf 'Required command not found: %s\n' "$command_name" >&2
        exit 127
    fi
done

if [[ -r overcloudrc ]]; then
    # shellcheck disable=SC1091
    source overcloudrc
elif [[ -n "${OS_CLOUD:-}" || -n "${OS_AUTH_URL:-}" ]]; then
    : # The OpenStack environment is already configured.
else
    printf 'Cannot find overcloudrc or an existing OpenStack environment\n' >&2
    exit 1
fi

if ! mapping_output=$(neutron nuage-switchport-mapping-list); then
    printf 'Failed to retrieve Nuage switchport mappings\n' >&2
    exit 1
fi

mapfile -t switchports < <(
    awk -v compute="$sriov_compute" '
        BEGIN { IGNORECASE = 1 }
        index(tolower($0), tolower(compute)) && $6 != "" {
            print $6
        }
    ' <<<"$mapping_output" | sort -u
)

if [[ ${#switchports[@]} -eq 0 ]]; then
    printf 'No Nuage switchports found for compute host: %s\n' "$sriov_compute" >&2
    exit 1
fi

if ! binding_output=$(neutron nuage-switchport-binding-list); then
    printf 'Failed to retrieve Nuage switchport bindings\n' >&2
    exit 1
fi

declare -A seen_ports=()
declare -a port_records=()
failed_ports=0

readonly table_headers='["PORT NAME","HOST ID","BINDING PROFILE","VIF DETAILS","VIF TYPE","VNIC TYPE","STATUS","IP ADDRESS(ES)","MAC ADDRESS"]'

for switchport in "${switchports[@]}"; do
    while read -r neutron_port; do
        [[ -n "$neutron_port" ]] || continue
        [[ -z "${seen_ports[$neutron_port]:-}" ]] || continue
        seen_ports[$neutron_port]=1

        if ! port_json=$(neutron port-show "$neutron_port" -f json); then
            printf 'Failed to retrieve Neutron port: %s\n' "$neutron_port" >&2
            failed_ports=$((failed_ports + 1))
            continue
        fi

        if ! jq -e '.' <<<"$port_json" >/dev/null 2>&1; then
            printf 'Neutron returned invalid JSON for port: %s\n' "$neutron_port" >&2
            failed_ports=$((failed_ports + 1))
            continue
        fi

        if ! port_fields=$(jq -c '
            def value($key):
                if $key == null then ""
                elif ($key | type) == "string" then $key
                else ($key | tojson)
                end;

            def fixed_ips:
                if (.fixed_ips | type) == "array" then
                    [.fixed_ips[] |
                        if type == "object" then (.ip_address // "")
                        else value(.)
                        end
                    ] | map(select(length > 0)) | join(",")
                elif (.fixed_ips | type) == "string" then
                    .fixed_ips
                else
                    ""
                end;

            [
                value(.name),
                value(.["binding:host_id"] // .binding_host_id),
                value(.["binding:profile"] // .binding_profile),
                value(.["binding:vif_details"] // .binding_vif_details),
                value(.["binding:vif_type"] // .binding_vif_type),
                value(.["binding:vnic_type"] // .binding_vnic_type),
                value(.status),
                fixed_ips,
                value(.mac_address // .mac_addr)
            ]
        ' <<<"$port_json"); then
            printf 'Failed to parse Neutron port: %s\n' "$neutron_port" >&2
            failed_ports=$((failed_ports + 1))
            continue
        fi

        port_records+=("$port_fields")
    done < <(
        awk -v switchport="$switchport" '
            index($0, switchport) && $4 != "" {
                print $4
            }
        ' <<<"$binding_output"
    )
done

if ((${#port_records[@]} > 0)); then
    printf '%s\n' "${port_records[@]}" | jq -sr --argjson headers "$table_headers" '
        def printable: gsub("[\u0000-\u001f\u007f]"; " ");

        map(map(printable)) as $rows
        | ([$headers] + $rows) as $table
        | [range(0; ($headers | length)) as $index
            | ([$table[][$index] | length] | max)] as $widths
        | $table[]
        | [to_entries[]
            | .value + (" " * ($widths[.key] - (.value | length)))]
        | join("  ")
    '
else
    printf 'No matching Neutron ports were retrieved.\n'
fi

printf '\nSummary for %s: %d port(s) retrieved; %d port(s) failed.\n' \
    "$sriov_compute" "${#port_records[@]}" "$failed_ports"
