# Multi-arch image (amd64 + aarch64), so no build.yaml is needed
FROM ghcr.io/home-assistant/base:3.24

# jq: read the add-on options and build the runtime configuration
# ip6tables: firewall for the Yggdrasil interface
RUN apk add --no-cache jq ip6tables

# yggdrasil comes from the Alpine 3.25 repo: 3.24 only ships 0.5.13, but crashes
# caused by malformed packets are fixed only in 0.5.14 and later. The package
# depends only on musl. Once base:3.25 exists, "--repository" can be dropped.
#
# IMPORTANT: --no-scripts, because the package's post-install script tries to
# load the tun kernel module with modprobe. That fails in ANY Docker build
# environment (no access to the host kernel) and would abort the build. It does
# not matter at runtime, since /dev/net/tun is provided via "devices:" in
# config.yaml.
RUN apk add --no-cache --no-scripts \
    --repository=https://dl-cdn.alpinelinux.org/alpine/v3.25/community \
    "yggdrasil>=0.5.14"

COPY run.sh /
RUN chmod a+x /run.sh

CMD [ "/run.sh" ]
