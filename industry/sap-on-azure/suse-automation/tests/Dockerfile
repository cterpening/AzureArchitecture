ARG BASE=python:3.13-slim@sha256:168d3a5d10f2152f8e8d77b6843ac82c22a846cfefeef7afdf9aa630404e82a7
FROM ${BASE}
RUN apt-get update && apt-get install -y --no-install-recommends procps xz-utils && rm -rf /var/lib/apt/lists/*
COPY salt.tar.xz /tmp/salt.tar.xz
RUN echo '358fafbd598eee4854848068bd56dc718a1a955f8d6f56b983831bcaa3b82eda  /tmp/salt.tar.xz' | sha256sum -c - \
 && tar -xJf /tmp/salt.tar.xz -C /opt && rm /tmp/salt.tar.xz \
 && ln -s /opt/salt/salt-call /usr/local/bin/salt-call && salt-call --version
