# Changelog

## 0.2.0

The existing configuration and IPv6 address are kept when updating.

### Added

- `peers` option: peers can be set directly in the add-on configuration.

### Changed

- Yggdrasil 0.5.15 (previously 0.5.12), base image on Alpine 3.24.
- The network interface now has the fixed name `ygg0` instead of `tun0`.
- Yggdrasil no longer starts if the firewall cannot be set up.
- `regenerate_config` now takes effect only once each time it is switched on.
- `/data/yggdrasil.conf` is no longer overwritten after it has been created.
- Documentation, description and log messages are now in English.

### Fixed

- The firewall had no effect if `tun0` was already in use, e.g. by a VPN.
- Ports published by other add-ons through Docker could bypass the firewall.
- Outbound connections over Yggdrasil failed because replies were dropped.

## 0.1.0

- Changed the slug to `ha_yggdrasil`. Home Assistant treats this as a new add-on.

## 0.0.3

- Firewall: only one TCP port is reachable over Yggdrasil, configurable with
  `allowed_port` (default: `8123`).

## 0.0.2

- Removed support for `armhf`, `armv7` and `i386`.

## 0.0.1

- First version with a persistent configuration and a permanent IPv6 address.
