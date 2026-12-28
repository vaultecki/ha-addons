#!/bin/sh
set -eu
umask 077

CONF_FILE=/data/yggdrasil.conf
OPTIONS_FILE=/data/options.json
REGENERATED_MARKER=/data/.regenerate_done
RUNTIME_CONF=/run/yggdrasil.conf
IFNAME=ygg0
CHAIN=YGGDRASIL_FILTER

log() { echo "[yggdrasil] $*"; }
die() { log "ERROR: $*"; exit 1; }

log "Starting add-on..."

[ -f "${OPTIONS_FILE}" ] || echo '{}' > "${OPTIONS_FILE}"
REGENERATE="$(jq -r '.regenerate_config // false' "${OPTIONS_FILE}")"
ALLOWED_PORT="$(jq -r '.allowed_port // 8123' "${OPTIONS_FILE}")"

# --- Identity: created once and never overwritten afterwards ---
#
# The marker makes "regenerate_config" take effect only ONCE each time it is
# switched on, even if the option is left enabled by mistake.
if [ "${REGENERATE}" != "true" ]; then
    rm -f "${REGENERATED_MARKER}"
elif [ -e "${REGENERATED_MARKER}" ]; then
    log "Option 'regenerate_config' is still enabled but has already been applied - ignoring it."
else
    log "Option 'regenerate_config' is enabled -> creating a new identity, the IPv6 address will change."
    rm -f "${CONF_FILE}"
fi

if [ ! -s "${CONF_FILE}" ]; then
    log "No existing configuration found in ${CONF_FILE} - generating a new one."
    # Write to a temp file first so that a failure does not leave a partial config
    yggdrasil -genconf > "${CONF_FILE}.tmp"
    mv "${CONF_FILE}.tmp" "${CONF_FILE}"
else
    log "Existing configuration found, keeping it."
fi

if [ "${REGENERATE}" = "true" ]; then
    touch "${REGENERATED_MARKER}"
fi

# --- Runtime configuration: identity + add-on options ---
#
# The interface name is fixed. With the default "auto", the kernel assigns the
# next free tunX - if tun0 is already taken (e.g. by a VPN), the firewall rules
# would be attached to the wrong interface.
yggdrasil -normaliseconf -json -useconffile "${CONF_FILE}" > "${RUNTIME_CONF}.tmp"
jq --arg ifname "${IFNAME}" --slurpfile options "${OPTIONS_FILE}" \
    '.IfName = $ifname | .Peers = (((.Peers // []) + ($options[0].peers // [])) | unique)' \
    "${RUNTIME_CONF}.tmp" > "${RUNTIME_CONF}"
rm -f "${RUNTIME_CONF}.tmp"

log "Configured peers: $(jq '.Peers | length' "${RUNTIME_CONF}")"
log "Yggdrasil IPv6 address (permanent):"
yggdrasil -address -useconffile "${RUNTIME_CONF}"

# --- Firewall: expose only the allowed port over Yggdrasil ---
#
# Because of "host_network: true", the rules end up in the netfilter of the HOST.
# Without them, every service on the host would be reachable via the Yggdrasil IP.
#
# Filtering happens in mangle/PREROUTING, i.e. BEFORE Docker's port forwarding
# (DNAT). The rules therefore cover both host services (INPUT) and ports
# published by other add-ons (FORWARD). Rules in INPUT alone would miss the latter.
#
# If anything fails, Yggdrasil is NOT started.

# Remove leftovers from version <= 0.1.0 (attached to tun0 in INPUT)
while ip6tables -D INPUT -i tun0 -j "${CHAIN}" 2>/dev/null; do :; done
ip6tables -F "${CHAIN}" 2>/dev/null || true
ip6tables -X "${CHAIN}" 2>/dev/null || true

setup_firewall() {
    # Remove rules from a previous start so that they do not pile up
    while ip6tables -t mangle -D PREROUTING -i "${IFNAME}" -j "${CHAIN}" 2>/dev/null; do :; done
    ip6tables -t mangle -N "${CHAIN}" 2>/dev/null || true

    ip6tables -t mangle -F "${CHAIN}" &&
    # Replies to connections opened by this host
    ip6tables -t mangle -A "${CHAIN}" -m conntrack --ctstate ESTABLISHED,RELATED -j RETURN &&
    ip6tables -t mangle -A "${CHAIN}" -p icmpv6 -j RETURN &&
    ip6tables -t mangle -A "${CHAIN}" -p tcp --dport "${ALLOWED_PORT}" -j RETURN &&
    ip6tables -t mangle -A "${CHAIN}" -j DROP &&
    ip6tables -t mangle -I PREROUTING -i "${IFNAME}" -j "${CHAIN}"
}

setup_firewall || die "Could not set up the firewall. Yggdrasil is not started for security reasons."
log "Firewall set: only port ${ALLOWED_PORT} (TCP) and ICMPv6 are reachable via ${IFNAME}."

log "Starting Yggdrasil..."
exec yggdrasil -useconffile "${RUNTIME_CONF}"
