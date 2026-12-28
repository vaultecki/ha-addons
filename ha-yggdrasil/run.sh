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
die() { log "FEHLER: $*"; exit 1; }

log "Starte Addon..."

[ -f "${OPTIONS_FILE}" ] || echo '{}' > "${OPTIONS_FILE}"
REGENERATE="$(jq -r '.regenerate_config // false' "${OPTIONS_FILE}")"
ALLOWED_PORT="$(jq -r '.allowed_port // 8123' "${OPTIONS_FILE}")"

# --- Identitaet: wird einmal erzeugt und danach nie wieder ueberschrieben ---
#
# Der Marker sorgt dafuer, dass "regenerate_config" pro Einschalten nur EINMAL
# wirkt, auch wenn die Option danach versehentlich aktiviert bleibt.
if [ "${REGENERATE}" != "true" ]; then
    rm -f "${REGENERATED_MARKER}"
elif [ -e "${REGENERATED_MARKER}" ]; then
    log "Option 'regenerate_config' ist noch aktiv, wurde aber bereits ausgefuehrt - wird ignoriert."
else
    log "Option 'regenerate_config' ist aktiviert -> neue Identitaet, die IPv6-Adresse aendert sich."
    rm -f "${CONF_FILE}"
fi

if [ ! -s "${CONF_FILE}" ]; then
    log "Keine bestehende Konfiguration in ${CONF_FILE} gefunden - generiere neue Konfiguration."
    # Erst in eine Temp-Datei, damit bei einem Fehler keine halbe Config liegen bleibt
    yggdrasil -genconf > "${CONF_FILE}.tmp"
    mv "${CONF_FILE}.tmp" "${CONF_FILE}"
else
    log "Bestehende Konfiguration gefunden, wird beibehalten."
fi

if [ "${REGENERATE}" = "true" ]; then
    touch "${REGENERATED_MARKER}"
fi

# --- Laufzeit-Konfiguration: Identitaet + Addon-Optionen ---
#
# Der Interface-Name wird fest vorgegeben. Mit dem Standard "auto" vergibt der
# Kernel das naechste freie tunX - ist tun0 schon belegt (z.B. durch ein VPN),
# wuerden die Firewall-Regeln am falschen Interface haengen.
yggdrasil -normaliseconf -json -useconffile "${CONF_FILE}" > "${RUNTIME_CONF}.tmp"
jq --arg ifname "${IFNAME}" --slurpfile options "${OPTIONS_FILE}" \
    '.IfName = $ifname | .Peers = (((.Peers // []) + ($options[0].peers // [])) | unique)' \
    "${RUNTIME_CONF}.tmp" > "${RUNTIME_CONF}"
rm -f "${RUNTIME_CONF}.tmp"

log "Konfigurierte Peers: $(jq '.Peers | length' "${RUNTIME_CONF}")"
log "Yggdrasil IPv6-Adresse (bleibt dauerhaft erhalten):"
yggdrasil -address -useconffile "${RUNTIME_CONF}"

# --- Firewall: nur den erlaubten Port ueber Yggdrasil erreichbar machen ---
#
# Wegen "host_network: true" landen die Regeln im Netfilter des HOSTS. Ohne sie
# waere jeder Dienst des Hosts ueber die Yggdrasil-IP erreichbar.
#
# Gefiltert wird in mangle/PREROUTING, also VOR Dockers Portweiterleitung (DNAT).
# Dadurch gelten die Regeln fuer Host-Dienste (INPUT) und fuer veroeffentlichte
# Ports anderer Addons (FORWARD) gleichermassen. Regeln nur in INPUT wuerden
# letztere durchlassen.
#
# Schlaegt etwas fehl, startet Yggdrasil NICHT.

# Altlast von Version <= 0.1.0 entfernen (hing in INPUT an tun0)
while ip6tables -D INPUT -i tun0 -j "${CHAIN}" 2>/dev/null; do :; done
ip6tables -F "${CHAIN}" 2>/dev/null || true
ip6tables -X "${CHAIN}" 2>/dev/null || true

setup_firewall() {
    # Regeln eines frueheren Starts entfernen, damit sich nichts aufbaut
    while ip6tables -t mangle -D PREROUTING -i "${IFNAME}" -j "${CHAIN}" 2>/dev/null; do :; done
    ip6tables -t mangle -N "${CHAIN}" 2>/dev/null || true

    ip6tables -t mangle -F "${CHAIN}" &&
    # Antworten auf Verbindungen, die von diesem Host ausgehen
    ip6tables -t mangle -A "${CHAIN}" -m conntrack --ctstate ESTABLISHED,RELATED -j RETURN &&
    ip6tables -t mangle -A "${CHAIN}" -p icmpv6 -j RETURN &&
    ip6tables -t mangle -A "${CHAIN}" -p tcp --dport "${ALLOWED_PORT}" -j RETURN &&
    ip6tables -t mangle -A "${CHAIN}" -j DROP &&
    ip6tables -t mangle -I PREROUTING -i "${IFNAME}" -j "${CHAIN}"
}

setup_firewall || die "Firewall konnte nicht gesetzt werden. Yggdrasil wird aus Sicherheitsgruenden nicht gestartet."
log "Firewall gesetzt: ueber ${IFNAME} ist nur Port ${ALLOWED_PORT} (TCP) sowie ICMPv6 erreichbar."

log "Starte Yggdrasil..."
exec yggdrasil -useconffile "${RUNTIME_CONF}"
