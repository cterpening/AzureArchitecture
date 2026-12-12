#!/bin/sh
set -eu
realm=OFFICE.EXAMPLE.TEST
dns=office.example.test
if [ "$1" = client ]; then exec sleep infinity; fi
if [ -f /var/lib/samba/private/drill-provisioned ]; then
    exec samba --foreground --no-process-group --debug-stdout
fi
# Keep the disposable SYSVOL extended attributes in Samba's container-local database.
cat > /etc/samba/smb.conf <<EOF
[global]
    netbios name = $(hostname -s)
    workgroup = OFFICE
    realm = $realm
    server role = active directory domain controller
    vfs objects = dfs_samba4 acl_xattr xattr_tdb
    xattr_tdb:file = /var/lib/samba/xattr.tdb
[sysvol]
    path = /var/lib/samba/sysvol
    read only = no
[netlogon]
    path = /var/lib/samba/sysvol/$dns/scripts
    read only = no
EOF
case "$1" in
  forest)
    samba-tool domain provision --realm="$realm" --domain=OFFICE --server-role=dc --dns-backend=SAMBA_INTERNAL --adminpass="$DRILL_PASSWORD" --host-ip="$NODE_ADDRESS"
    ;;
  replica)
    export PASSWD="$DRILL_PASSWORD"
    samba-tool domain join "$dns" DC --server="branch.$dns" --dns-backend=SAMBA_INTERNAL --site=AzureEast --username='OFFICE\Administrator'
    ;;
  *) exit 2 ;;
esac
touch /var/lib/samba/private/drill-provisioned
exec samba --foreground --no-process-group --debug-stdout
