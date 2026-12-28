# Home Assistant Add-ons

Add-on repository for [Home Assistant](https://www.home-assistant.io/).

## Installation

1. In Home Assistant, open the add-on store under **Settings → Add-ons**
   (called **Apps** in newer versions).
2. Choose **Repositories** in the three-dot menu and add this URL:

   ```
   https://github.com/vaultecki/ha-addons
   ```

3. Select the add-on in the store and install it. Home Assistant builds the
   image locally, which can take a few minutes.

## Add-ons

| Add-on | Description | Architectures |
|---|---|---|
| [Yggdrasil (persistent)](ha-yggdrasil/README.md) | Makes Home Assistant reachable over the Yggdrasil overlay network at a permanent IPv6 address, with a firewall for all other ports. ([Changelog](ha-yggdrasil/CHANGELOG.md)) | `amd64`, `aarch64` |

## License

Copyright 2026 ecki. Licensed under the [Apache License 2.0](LICENSE), see also
[NOTICE](NOTICE). Software installed by the add-ons has its own licenses, listed in
the README of each add-on.
