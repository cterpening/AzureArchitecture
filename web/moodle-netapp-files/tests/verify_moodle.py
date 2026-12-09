"""Exercise the real Moodle web upload on node A and read the course file on node B."""
import argparse
import base64
from contextlib import ExitStack
import hashlib
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
MYSQL = "mysql:8.4@sha256:32e5836cf9530d670b55a27114f647c7d6bca27efacb87b47f83b41e7362c378"
COVER = base64.b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jXYkAAAAASUVORK5CYII=")


def run(*args, data=None):
    return subprocess.check_output([str(v) for v in args], input=data, text=True).strip()


def verify(image):
    run("docker", "run", "--rm", "--network", "none", "--entrypoint", "bash",
        "-v", f"{ROOT / 'bootstrap.sh'}:/fixture/bootstrap.sh:ro", image, "-ec", """
bash -n /fixture/bootstrap.sh
sed -n "/^cat >.*start-moodle <<'SCRIPT'$/,/^SCRIPT$/p" /fixture/bootstrap.sh | sed '1d;$d' >/tmp/start-moodle
test -s /tmp/start-moodle
bash -n /tmp/start-moodle
mkdir -p /srv/moodledata/data
chmod 0777 /srv/moodledata/data
# Even a writable local directory must fail before credentials or Docker are touched.
if bash /tmp/start-moodle || test -e /run/moodle; then exit 1; fi
""")
    stem = "moodle-" + uuid.uuid4().hex[:10]
    database, first, second = [stem + s for s in ("-db", "-a", "-b")]
    with tempfile.TemporaryDirectory() as tmp, ExitStack() as cleanup:
        directory = Path(tmp)
        secret_dir = directory / "secrets"
        secret_dir.mkdir()
        for name in ("moodle_db_password", "root_password", "admin_password"):
            path = secret_dir / name
            path.write_text("Aa1!" + secrets.token_hex(24))
            os.chmod(path, 0o644)
        (directory / "course-cover.png").write_bytes(COVER)
        run("docker", "network", "create", "--internal", stem)
        cleanup.callback(subprocess.run, ["docker", "network", "rm", stem], check=False)
        data_volume, cert_volume = stem + "-data", stem + "-certs"
        for volume in (data_volume, cert_volume):
            run("docker", "volume", "create", volume)
            cleanup.callback(subprocess.run, ["docker", "volume", "rm", volume], check=False)
        run("docker", "run", "--rm", "--network", "none", "-v", cert_volume + ":/certs",
            "--entrypoint", "sh", image, "-ec", """
cd /certs
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=fixture-ca -keyout ca.key -out ca.pem 2>/dev/null
openssl req -new -newkey rsa:2048 -nodes -subj /CN=database -keyout server.key -out server.csr 2>/dev/null
printf 'subjectAltName=DNS:database\nextendedKeyUsage=serverAuth\n' > server.ext
openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 2 -extfile server.ext -out server.pem 2>/dev/null
chown 999:999 server.key
chmod 600 server.key
""")
        (directory / "ca.pem").write_text(run("docker", "run", "--rm", "--network", "none", "-v", cert_volume + ":/certs:ro",
                                              "--entrypoint", "cat", image, "/certs/ca.pem") + "\n")
        run("docker", "run", "-d", "--name", database, "--network", stem, "--network-alias", "database",
            "--network-alias", "wrong-certificate-name",
            "-v", f"{secret_dir}:/run/secrets:ro", "-v", cert_volume + ":/certs:ro",
            "-e", "MYSQL_ROOT_PASSWORD_FILE=/run/secrets/root_password", "-e", "MYSQL_DATABASE=moodle", "-e", "MYSQL_USER=moodle",
            "-e", "MYSQL_PASSWORD_FILE=/run/secrets/moodle_db_password", MYSQL, "--ssl-ca=/certs/ca.pem", "--ssl-cert=/certs/server.pem",
            "--ssl-key=/certs/server.key", "--require-secure-transport=ON", "--collation-server=utf8mb4_unicode_ci")
        cleanup.callback(subprocess.run, ["docker", "rm", "-fv", database], check=False)
        for _ in range(90):
            result = subprocess.run(["docker", "exec", database, "mysqladmin", "ping", "-h", "127.0.0.1", "--silent"],
                                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if result.returncode == 0:
                break
            time.sleep(2)
        else:
            raise RuntimeError("MySQL did not start")
        for node in (first, second):
            run("docker", "run", "-d", "--name", node, "--network", stem,
                "-e", "MOODLE_DB_HOST=database", "-e", "MOODLE_DB_USER=moodle", "-e", "MOODLE_WWWROOT=http://moodle.test",
                "-v", f"{secret_dir / 'moodle_db_password'}:/run/secrets/moodle_db_password:ro",
                "-v", f"{directory / 'ca.pem'}:/etc/ssl/certs/ca-certificates.crt:ro",
                "-v", f"{ROOT / 'tests/course.php'}:/fixture/course.php:ro",
                "-v", f"{directory / 'course-cover.png'}:/fixture/course-cover.png:ro",
                "-v", data_volume + ":/var/moodledata", image)
            cleanup.callback(subprocess.run, ["docker", "rm", "-fv", node], check=False)
        # The password travels on stdin and stays out of CLI error messages.
        run("docker", "exec", "-i", "-u", "www-data", first, "sh", "-ec",
            'read -r pw; exec php admin/cli/install_database.php --agree-license --fullname=Fixture --shortname=Fixture --adminuser=operator --adminemail=fixture@example.org --adminpass="$pw"',
            data=(secret_dir / "admin_password").read_text() + "\n")

        def php(node, *args):
            return json.loads(run("docker", "exec", "-u", "www-data", node, "php", "/fixture/course.php", *args))

        setup = php(first, "prepare")
        upload = run("docker", "exec", "-i", first, "sh", "-ec",
                     'read -r token; exec curl -fsS --resolve moodle.test:80:127.0.0.1 -F "token=$token" -F file_1=@/fixture/course-cover.png http://moodle.test/webservice/upload.php',
                     data=setup["token"] + "\n")
        draft = json.loads(upload)
        assert isinstance(draft, list) and draft[0]["filename"] == "course-cover.png", draft
        published = php(first, "publish", setup["course"], draft[0]["itemid"])
        assert published["hash"] == hashlib.sha1(COVER).hexdigest()
        run("docker", "stop", first)
        content = subprocess.check_output(["docker", "exec", "-i", second, "curl", "-fsS", "--get", "--data-urlencode", "token@-",
                                           "--resolve", "moodle.test:80:127.0.0.1", "http://moodle.test" + published["path"]],
                                          input=setup["token"].encode())
        assert content == COVER, f"Node B returned {len(content)} bytes, starting with {content[:240]!r}"
        assert setup["token"] not in run("docker", "logs", second), "Access log exposed the service token"
        assert php(second, "read", setup["course"]) == {"course": "shared-proof", "sha256": hashlib.sha256(COVER).hexdigest()}
        # Both names resolve to the same container. Only 'database' is in its certificate.
        invalid = subprocess.run(["docker", "exec", "-e", "MOODLE_DB_HOST=wrong-certificate-name", "-u", "www-data",
                                  second, "php", "/fixture/course.php", "read", str(setup["course"])],
                                 capture_output=True, text=True)
        assert invalid.returncode != 0 and "database connection failed" in (invalid.stdout + invalid.stderr).lower(), invalid
        print("Moodle served the same course file on B after A stopped, rejected the mismatched database certificate and kept the token out of the access log.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", default="moodle-anf:5.3.2")
    verify(parser.parse_args().image)
