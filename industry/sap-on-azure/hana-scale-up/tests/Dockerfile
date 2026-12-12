FROM mirror.gcr.io/library/debian:trixie-slim
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends pacemaker pacemaker-cli-utils corosync resource-agents \
    && rm -rf /var/lib/apt/lists/*
