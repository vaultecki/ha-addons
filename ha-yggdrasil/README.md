# Yggdrasil (persistent)

Connects Home Assistant to the [Yggdrasil](https://yggdrasil-network.github.io/)
overlay network: permanent IPv6 address, inbound connections and local peer
discovery via multicast.

## Difference from the original add-on (averyanalex/ha-addons)

The original effectively recreated its configuration file on **every restart**,
because this line empties the target file before yggdrasil reads it:

```sh
yggdrasil -normaliseconf -useconffile ${conf_file} > ${conf_file}
```

The shell sets up the `>` redirection before the program starts, so the file is
already empty when yggdrasil reads it. yggdrasil then generates new defaults,
including a new `PrivateKey`, which changes the IPv6 address on every restart.

This add-on creates `/data/yggdrasil.conf` once and does not overwrite it
afterwards. On every start, it combines that file with the add-on options into a
separate runtime configuration. It also uses the prebuilt `yggdrasil` package
from the Alpine repository instead of building from source.

## Setup

1. Add `https://github.com/vaultecki/ha-addons` as a repository in the add-on
   store (three-dot menu → Repositories), or copy the `ha-yggdrasil` directory
   to `/addons/`.
2. Install and start the add-on.
3. The permanent IPv6 address appears in the logs.

## Options

| Option | Default | Description |
|---|---|---|
| `allowed_port` | `8123` | The only TCP port reachable over Yggdrasil |
| `peers` | `[]` | Peers to connect to |
| `regenerate_config` | `false` | Create a new identity and IPv6 address, see below |

## Peers

Devices on the same local network are found automatically via multicast. To
connect to the public Yggdrasil network, add one or more entries from the
[public peer list](https://publicpeers.neilalexander.dev/) to the `peers` option
and restart the add-on:

```yaml
peers:
  - tls://peer.example.org:443
  - quic://peer2.example.org:443
```

## Firewall (important!)

This add-on runs with `host_network: true` and therefore shares the network stack
of the entire host. Without additional protection, your Yggdrasil address would
expose not only Home Assistant but every service on your host (MQTT, Samba, SSH,
etc.).

`run.sh` therefore sets `ip6tables` rules for the Yggdrasil interface `ygg0` on
every start. Only the following is allowed in:

- new connections to exactly one TCP port, set with the `allowed_port` option
  (the default `8123` also works for the Android and iOS apps)
- ICMPv6 (ping and diagnostics)
- replies to connections opened by your host

Everything else is dropped, including ports that other add-ons publish through
Docker. If the rules cannot be set, Yggdrasil does not start.

The rules live in the netfilter of the **host**, not just in the container, and
are replaced on every start so that they do not pile up. The interface name is
fixed; an `IfName` in the configuration file is ignored.

## Security

The allowed port (Home Assistant itself by default) is reachable by everyone on
the Yggdrasil network. Use strong passwords and preferably two-factor
authentication.

## Backups contain the private key

**Home Assistant backups of this add-on include `/data/yggdrasil.conf` and with
it your Yggdrasil private key.** This is intentional: it lets you keep the same
IPv6 address after restoring a backup.

Anyone who has this key can impersonate your node on the Yggdrasil network and
take over its IPv6 address. The key alone does not grant access to Home Assistant.

- Encrypt your backups and store the encryption key separately.
- If an unprotected backup may have been exposed, create a new identity with
  `regenerate_config`. Your IPv6 address will change.
- Restoring a backup made before that brings the old key back.

## Resetting the identity

If you really need a new identity and address, set `regenerate_config` to `true`
and restart the add-on. This takes effect only once each time it is switched on;
further restarts keep the new address. To reset again, switch the option off,
start the add-on, and switch it back on.

## License and credits

Copyright 2026 ecki. Licensed under the
[Apache License 2.0](https://github.com/vaultecki/ha-addons/blob/main/LICENSE), see
also [NOTICE](https://github.com/vaultecki/ha-addons/blob/main/NOTICE).

This add-on is based on the
[Yggdrasil add-on by AveryanAlex](https://github.com/averyanalex/ha-addons)
(Apache License 2.0) and has been substantially modified.

The license above covers only the files in this repository. When Home Assistant
builds the image, it downloads third-party software with its own licenses,
including:

| Software | License |
|---|---|
| [Yggdrasil](https://github.com/yggdrasil-network/yggdrasil-go) | LGPL-3.0 with a linking exception |
| [iptables / ip6tables](https://www.netfilter.org/projects/iptables/) | GPL-2.0-or-later |
| [jq](https://github.com/jqlang/jq) | MIT |
| [Home Assistant base image](https://github.com/home-assistant/docker-base) | Apache-2.0, plus the licenses of the packages it contains |

This is an unofficial community project. It is not affiliated with or endorsed by
the Yggdrasil project or Home Assistant.
