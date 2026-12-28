# Yggdrasil (persistent)

Verbindet Home Assistant mit dem [Yggdrasil](https://yggdrasil-network.github.io/)
Overlay-Netzwerk: feste IPv6-Adresse, eingehende Verbindungen, lokale
Peer-Discovery per Multicast.

## Unterschied zum Original-Addon (averyanalex/ha-addons)

Im Original wurde die Konfigurationsdatei bei **jedem Neustart** faktisch neu
erzeugt, weil folgende Zeile die Zieldatei leert, bevor yggdrasil sie einliest:

```sh
yggdrasil -normaliseconf -useconffile ${conf_file} > ${conf_file}
```

Die Shell setzt die `>`-Umleitung ein, bevor das Programm startet - die Datei
ist zum Zeitpunkt des Lesens durch yggdrasil bereits leer. yggdrasil generiert
daraufhin neue Default-Werte (inkl. neuem `PrivateKey`), was die IPv6-Adresse
bei jedem Neustart aendert.

Dieses Addon erzeugt `/data/yggdrasil.conf` einmalig und ueberschreibt sie danach
nicht mehr. Bei jedem Start wird daraus zusammen mit den Addon-Optionen eine
separate Laufzeit-Konfiguration gebaut. Ausserdem nutzt es das fertige
`yggdrasil`-Paket aus dem Alpine-Repository statt eines eigenen Quellcode-Builds.

## Ersteinrichtung

1. `https://github.com/vaultecki/ha-addons` als Repository hinzufuegen
   (Einstellungen -> Add-ons -> Add-on Store -> Drei-Punkte-Menue ->
   Repositories) oder das Verzeichnis `ha-yggdrasil` nach `/addons/` kopieren.
2. Addon installieren und starten.
3. In den Logs erscheint die dauerhafte IPv6-Adresse.

## Peers

Lokale Geraete im selben Netzwerk werden automatisch per Multicast gefunden. Fuer
eine Verbindung zum oeffentlichen Yggdrasil-Netz trage in der Addon-Option
`peers` einen oder mehrere Eintraege aus der Public-Peer-Liste ein
(https://publicpeers.neilalexander.dev/) und starte das Addon neu:

```yaml
peers:
  - tls://peer.example.org:443
  - quic://peer2.example.org:443
```

## Firewall (wichtig!)

Weil dieses Addon mit `host_network: true` läuft, teilt es sich den Netzwerk-Stack
mit dem gesamten Host. Ohne zusätzlichen Schutz wäre über deine Yggdrasil-IP
nicht nur Home Assistant erreichbar, sondern jeder Dienst deines Hosts
(MQTT, Samba, SSH, etc.).

Deshalb setzt `run.sh` bei jedem Start `ip6tables`-Regeln für das
Yggdrasil-Interface `ygg0`. Durchgelassen werden nur:

- neue Verbindungen auf genau einen TCP-Port, einstellbar über die Option
  `allowed_port` (Standard: `8123`, passt auch für die Android/iOS-App)
- ICMPv6 (Ping/Diagnose)
- Antworten auf Verbindungen, die dein Host selbst aufgebaut hat

Alles andere wird verworfen, auch Ports, die andere Add-ons über Docker
veröffentlichen. Lassen sich die Regeln nicht setzen, startet Yggdrasil nicht.

Die Regeln landen im Netfilter des **Hosts** (nicht nur im Container) und
werden bei jedem Start ersetzt, damit sich nichts doppelt aufbaut. Der
Interface-Name ist fest vorgegeben; ein `IfName` in der Konfigurationsdatei
wird ignoriert.

## Konfiguration zuruecksetzen

Falls du wirklich eine neue Identitaet/IP brauchst: Addon-Option
`regenerate_config` auf `true` setzen und das Addon neu starten. Das wirkt pro
Einschalten nur einmal; weitere Neustarts behalten die neue IP. Fuer ein erneutes
Zuruecksetzen die Option ausschalten, das Addon starten und sie wieder einschalten.

## Sicherheitshinweis

Der freigegebene Port (standardmaessig Home Assistant selbst) ist fuer jeden im
Yggdrasil-Netz erreichbar. Verwende starke Passwoerter und am besten
Zwei-Faktor-Authentifizierung.
