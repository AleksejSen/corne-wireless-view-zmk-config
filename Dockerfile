# Local ZMK build environment.
# The image tag must match the Zephyr version pinned by ZMK's app/west.yml
# (currently v4.1.0+zmk-fixes -> 4.1-branch).
ARG ZMK_IMAGE_TAG=4.1-branch
FROM docker.io/zmkfirmware/zmk-build-arm:${ZMK_IMAGE_TAG}

# The west workspace (zmk, zephyr, modules) lives in a volume mounted here,
# the repo itself is mounted read-only at /zmk-config.
WORKDIR /workspace

COPY scripts/docker-entrypoint.sh /usr/local/bin/zmk-build
RUN chmod +x /usr/local/bin/zmk-build

ENTRYPOINT ["zmk-build"]
