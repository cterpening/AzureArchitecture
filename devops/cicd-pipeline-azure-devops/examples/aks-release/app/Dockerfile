FROM docker.io/nginxinc/nginx-unprivileged@sha256:0c79d56aee561a1d81c63f00eee5fb5fe29279560cdc55e91425133104c7fbe6
ARG RELEASE
RUN test -n "$RELEASE" && printf '%s\n' "$RELEASE" > /tmp/release
COPY --chown=101:101 ready /usr/share/nginx/html/ready
USER root
RUN cp /tmp/release /usr/share/nginx/html/index.html
USER 101
