# Multi-Arch-Image (amd64 + aarch64), daher ist keine build.yaml mehr noetig
FROM ghcr.io/home-assistant/base:3.24

# jq: Addon-Optionen auslesen und Laufzeit-Konfiguration bauen
# ip6tables: Firewall fuer das Yggdrasil-Interface
RUN apk add --no-cache jq ip6tables

# yggdrasil kommt aus dem Alpine-3.25-Repo: 3.24 liefert nur 0.5.13, erst ab
# 0.5.14 sind Abstuerze durch manipulierte Pakete behoben. Das Paket haengt nur
# von musl ab. Sobald es base:3.25 gibt, kann "--repository" entfallen.
#
# WICHTIG: --no-scripts, weil das Post-Install-Skript des yggdrasil-Pakets per
# modprobe versucht, das tun-Kernelmodul zu laden. Das schlaegt in JEDER
# Docker-Build-Umgebung fehl (kein Zugriff auf den Host-Kernel) und wuerde den
# Build sonst immer abbrechen. Zur Laufzeit ist das irrelevant, da /dev/net/tun
# bereits ueber "devices:" in config.yaml bereitgestellt wird.
RUN apk add --no-cache --no-scripts \
    --repository=https://dl-cdn.alpinelinux.org/alpine/v3.25/community \
    "yggdrasil>=0.5.14"

COPY run.sh /
RUN chmod a+x /run.sh

CMD [ "/run.sh" ]
