FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends samba winbind samba-dsdb-modules samba-vfs-modules krb5-user dnsutils ldap-utils libsasl2-modules-gssapi-mit smbclient iproute2 && rm -rf /var/lib/apt/lists/*
COPY start.sh /usr/local/bin/start-drill
ENTRYPOINT ["/bin/sh", "/usr/local/bin/start-drill"]
