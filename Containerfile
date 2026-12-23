# The base already has: NVIDIA driver, Steam, Lutris, Tailscale, Distrobox,
# Docker, Podman, VS Code, virt-manager and the NVIDIA container toolkit.
ARG BASE_IMAGE=ghcr.io/ublue-os/bazzite-dx-nvidia:stable

# Build inputs, mounted during the build but not copied into the image.
FROM scratch AS ctx
COPY build_files /build_files
COPY system_files /system_files
# The glob lets the build work before a signing key exists.
# README.md is only here because a COPY needs at least one match.
COPY README.md cosign.pu[b] /

FROM ${BASE_IMAGE}
# Where this image is published, e.g. ghcr.io/you/lapisite. Set by CI.
ARG IMAGE_REF=""

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    IMAGE_REF="${IMAGE_REF}" bash /ctx/build_files/build.sh

RUN bash -c 'bootc container lint'
