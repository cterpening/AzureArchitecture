ARG BASE_IMAGE=mirror.gcr.io/library/debian:trixie-slim
FROM ${BASE_IMAGE}
RUN sed -i 's|http://deb.debian.org|https://deb.debian.org|g' /etc/apt/sources.list.d/debian.sources \
    && apt-get update \
    && apt-get install -y --no-install-recommends nfs-ganesha nfs-ganesha-mem libnfs-utils rpcbind ca-certificates \
    && rm -rf /var/lib/apt/lists/*
COPY ganesha.conf /etc/ganesha/ganesha.conf
CMD ["sh", "-ec", "mkdir -p /run/ganesha /run/rpcbind; rpcbind; exec ganesha.nfsd -F -L /dev/stderr"]
