#!/bin/bash
# cloud-init executes this as root on each gallery-image replica.
set -euo pipefail
umask 077
install -d /etc/moodle /srv/moodledata
printf '%s' '__SETTINGS_B64__' | base64 -d >/etc/moodle/settings.json
source_path=$(jq -er '.nfs_source' /etc/moodle/settings.json)
findmnt --fstab --mountpoint /srv/moodledata >/dev/null || \
  printf '%s /srv/moodledata nfs4 vers=4.1,hard,proto=tcp,sec=sys,_netdev,nofail 0 0\n' "$source_path" >>/etc/fstab

cat >/usr/local/sbin/start-moodle <<'SCRIPT'
#!/bin/bash
set -euo pipefail
umask 077
config=/etc/moodle/settings.json
[[ $(findmnt -n -o FSTYPE --mountpoint /srv/moodledata) == nfs4 ]]
# The owner prepares this UID/GID on the NFS export before starting the site.
setpriv --reuid=33 --regid=33 --clear-groups test -w /srv/moodledata/data
install -d -m 0700 /run/moodle
token=$(curl --fail --silent --show-error --noproxy '*' -G -H 'Metadata: true' \
  --data-urlencode 'api-version=2018-02-01' --data-urlencode 'resource=https://vault.azure.net' \
  --data-urlencode "client_id=$(jq -er '.identity_client_id' "$config")" \
  http://169.254.169.254/metadata/identity/oauth2/token | jq -er .access_token)
secret_uri=$(jq -er '.database_secret_uri | select(test("^https://[a-zA-Z0-9-]+[.]vault[.]azure[.]net/secrets/[a-zA-Z0-9-]+$"))' "$config")
# Pass the bearer header through stdin so that it stays out of process arguments.
printf 'Authorization: Bearer %s\n' "$token" | curl --fail --silent --show-error --header @- \
  "$secret_uri?api-version=7.4" | jq -jer '.value | select(type == "string" and length > 0)' >/run/moodle/db.tmp
chown 33:33 /run/moodle/db.tmp
chmod 0400 /run/moodle/db.tmp
mv /run/moodle/db.tmp /run/moodle/db-password
export MOODLE_WWWROOT=$(jq -er '.wwwroot' "$config")
export MOODLE_DB_HOST=$(jq -er '.database_host' "$config")
docker rm -f moodle-web >/dev/null 2>&1 || true
exec docker run --pull=never --rm --name moodle-web -p 80:80 \
  --mount type=bind,src=/srv/moodledata/data,dst=/var/moodledata \
  --mount type=bind,src=/run/moodle/db-password,dst=/run/secrets/moodle_db_password,readonly \
  -e MOODLE_WWWROOT -e MOODLE_DB_HOST -e MOODLE_DB_USER=moodle \
  "$(jq -er '.app_image_id' "$config")"
SCRIPT
chmod 0700 /usr/local/sbin/start-moodle
cat >/etc/systemd/system/moodle-web.service <<'UNIT'
[Unit]
Description=Moodle web server with shared NetApp Files storage
After=network-online.target docker.service
Requires=docker.service
RequiresMountsFor=/srv/moodledata
StartLimitIntervalSec=0
[Service]
ExecStart=/usr/local/sbin/start-moodle
ExecStop=-/usr/bin/docker stop moodle-web
Restart=always
RestartSec=30
[Install]
WantedBy=multi-user.target
UNIT
cat >/etc/systemd/system/moodle-cron.service <<'UNIT'
[Unit]
Description=Run Moodle scheduled tasks
After=moodle-web.service
[Service]
Type=oneshot
ExecStart=/usr/bin/docker exec -u www-data moodle-web php admin/cli/cron.php
UNIT
cat >/etc/systemd/system/moodle-cron.timer <<'UNIT'
[Unit]
Description=Check the Moodle task queue each minute
[Timer]
OnCalendar=*-*-* *:*:00
RandomizedDelaySec=5
[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now moodle-cron.timer
systemctl enable --now moodle-web.service
