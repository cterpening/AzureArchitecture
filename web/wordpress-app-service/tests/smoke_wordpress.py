"""Start an isolated Docker/MySQL WordPress installation and remove its test resources."""
import argparse
from contextlib import ExitStack
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import time
from uuid import uuid4

APP = Path(__file__).resolve().parents[1]
AKS = APP.parent / "wordpress-aks"
sys.path.insert(0, str(APP / "scripts"))
from bootstrap_database import user_sql

MYSQL_IMAGE = "mysql:8.4@sha256:32e5836cf9530d670b55a27114f647c7d6bca27efacb87b47f83b41e7362c378"
DB_HOST = "mysql-wpreview.mysql.database.azure.com"
SITE_HOST = "wp.example.test"


def run(*args, data=None, env=None, check=True):
    return subprocess.run(args, input=data, text=True, capture_output=True, check=check,
                          encoding="utf-8", errors="replace", timeout=300,
                          env={**os.environ, **(env or {})})


def wait_for(check, description, seconds=240):
    start = time.monotonic()
    while time.monotonic() - start < seconds:
        if check():
            return
        time.sleep(3)
    raise RuntimeError("Timed out waiting for " + description)


def create_certificates(directory, openssl):
    server = directory / "server-tls"
    server.mkdir()
    ca_key = directory / "ca-key.pem"
    ca = server / "ca.pem"
    request = directory / "server.csr"
    extensions = directory / "extensions.conf"
    extensions.write_text(f"subjectAltName=DNS:{DB_HOST}\nextendedKeyUsage=serverAuth\n", encoding="ascii")
    run(openssl, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-subj", "/CN=WordPress Local Test CA",
        "-days", "1", "-keyout", ca_key, "-out", ca)
    run(openssl, "req", "-new", "-newkey", "rsa:2048", "-nodes", "-subj", f"/CN={DB_HOST}",
        "-keyout", server / "server-key.pem", "-out", request)
    # The disposable MySQL container runs its server as a different Linux UID.
    (server / "server-key.pem").chmod(0o644)
    run(openssl, "x509", "-req", "-in", request, "-CA", ca, "-CAkey", ca_key, "-CAcreateserial",
        "-days", "1", "-extfile", extensions, "-out", server / "server-cert.pem")
    return server


def start_container(cleanup, name, network, image, env, mounts, command=(), aliases=()):
    args = ["docker", "run", "-d", "--name", name, "--network", network]
    for alias in aliases:
        args.extend(["--network-alias", alias])
    for key in env:
        args.extend(["-e", key])
    for mount in mounts:
        args.extend(["-v", mount])
    container = run(*args, image, *command, env=env).stdout.strip()
    cleanup.callback(run, "docker", "rm", "-fv", container, check=False)
    return container


def smoke(starter, openssl, directory, cleanup):
    prefix = "wp-smoke-" + uuid4().hex[:12]
    network = run("docker", "network", "create", prefix).stdout.strip()
    cleanup.callback(run, "docker", "network", "rm", network, check=False)
    volume = run("docker", "volume", "create", prefix + "-content").stdout.strip()
    cleanup.callback(run, "docker", "volume", "rm", volume, check=False)

    tls = create_certificates(directory, openssl)
    root_password = secrets.token_hex(32)
    db_password = secrets.token_hex(32)
    owner_password = secrets.token_hex(32)
    db = start_container(cleanup, prefix + "-db", network, MYSQL_IMAGE,
                         {"MYSQL_ROOT_PASSWORD": root_password}, [f"{tls}:/testtls:ro"],
                         ["--require-secure-transport=ON", "--ssl-ca=/testtls/ca.pem",
                          "--ssl-cert=/testtls/server-cert.pem", "--ssl-key=/testtls/server-key.pem"], [DB_HOST])

    def sql(statement):
        return run("docker", "exec", "-i", "-e", "MYSQL_PWD", db, "mysql", "-uroot", "--protocol=TCP",
                   "--host=127.0.0.1", "--ssl-mode=REQUIRED", "--batch", "--skip-column-names",
                   data=statement, env={"MYSQL_PWD": root_password}, check=False)

    wait_for(lambda: sql("SELECT 1;").returncode == 0, "MySQL to accept TLS connections")
    if sql("CREATE DATABASE wordpress CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;\n" + user_sql(db_password)).returncode:
        raise RuntimeError("The isolated MySQL bootstrap failed.")
    print("Initialized the database-scoped TLS user.", flush=True)

    if starter == "aks":
        workload = (AKS / "kubernetes/workload.yaml").read_text(encoding="utf-8")
        image = re.search(r"^\s*image:\s*(\S+)\s*$", workload, re.MULTILINE).group(1)
        secret_dir = directory / "csi"
        secret_dir.mkdir()
        (secret_dir / "wordpress-db-password").write_text(db_password, encoding="ascii")
        (secret_dir / "wordpress-signing-secret").write_text(secrets.token_hex(32), encoding="ascii")
        mounts = [f"{secret_dir}:/mnt/wordpress:ro", f"{AKS / 'kubernetes/wp-config.php'}:/var/www/html/wp-config.php:ro",
                  f"{volume}:/var/www/html/wp-content/uploads"]
        env = {"WORDPRESS_DB_HOST": DB_HOST, "WORDPRESS_SITE_URL": f"https://{SITE_HOST}"}
        wp_load = "/var/www/html/wp-load.php"
    else:
        template = (APP / "bicep/main.bicep").read_text(encoding="utf-8")
        tag = re.search(r"^param imageTag string = '([^']+)'", template, re.MULTILINE).group(1)
        image = "mcr.microsoft.com/appsvc/wordpress-debian-php:" + tag
        mounts = [f"{volume}:/home"]
        env = json.loads((APP / "wordpress-settings.json").read_text(encoding="utf-8"))
        env.update(WEBSITE_HOSTNAME=SITE_HOST, DATABASE_HOST=DB_HOST, DATABASE_PASSWORD=db_password,
                   WORDPRESS_ADMIN_USER="wpowner", WORDPRESS_ADMIN_EMAIL="owner@example.test",
                   WORDPRESS_ADMIN_PASSWORD=owner_password)
        wp_load = "/home/site/wwwroot/wp-load.php"

    # Keep the image's public trust store and add only our disposable database CA.
    original = run("docker", "run", "--rm", "--entrypoint", "cat", image, "/etc/ssl/certs/ca-certificates.crt").stdout
    bundle = directory / "test-trust-bundle.pem"
    bundle.write_text(original + "\n" + (tls / "ca.pem").read_text(), encoding="ascii")
    mounts.append(f"{bundle}:/etc/ssl/certs/ca-certificates.crt:ro")
    web = start_container(cleanup, prefix + "-web", network, image, env, mounts)

    def php(code, data=None):
        return run("docker", "exec", "-i", web, "php", "-d", "display_errors=stderr", "-r", code,
                   data=data, check=False)

    if starter == "aks":
        wait_for(lambda: run("docker", "exec", web, "test", "-s", "/var/www/html/wp-settings.php",
                             check=False).returncode == 0, "the container to copy WordPress")
        installer = (AKS / "scripts/install.php").read_text(encoding="utf-8").removeprefix("<?php")
        account = json.dumps({"title": "Smoke site", "user": "wpowner", "email": "owner@example.test",
                              "password": owner_password})
        for message in ("WordPress installed.", "already installed"):
            result = php(installer, account)
            if result.returncode or message not in result.stdout:
                raise RuntimeError("The AKS PHP installer did not report " + message)

    bootstrap = f"$_SERVER['HTTP_HOST']='{SITE_HOST}'; $_SERVER['REQUEST_URI']='/'; require '{wp_load}';"
    verify = bootstrap + """
        $user = get_user_by('login', 'wpowner');
        if (!$user || !wp_check_password(trim(fgets(STDIN)), $user->user_pass, $user->ID)) exit(3);
        $tls = $wpdb->get_row("SHOW SESSION STATUS LIKE 'Ssl_cipher'", ARRAY_N);
        if (empty($tls[1])) exit(4);
        echo 'verified';
    """
    wait_for(lambda: php(verify, owner_password + "\n").stdout.strip() == "verified",
             "the installed owner and an active database TLS cipher")
    post = php(bootstrap + "echo wp_insert_post(['post_type'=>'post','post_title'=>'Restore check','post_status'=>'publish']);")
    post_id = post.stdout.strip()
    if post.returncode or not post_id.isdigit() or int(post_id) < 1:
        raise RuntimeError("WordPress could not create the verification post.")
    run("docker", "restart", web)
    # Simulate TLS termination at the ingress; the HTTP request stays in the container.
    probe = """
        $ctx = stream_context_create(['http' => ['header' => "Host: wp.example.test\\r\\nX-Forwarded-Proto: https\\r\\n",
                                                'timeout' => 6, 'follow_location' => 0, 'ignore_errors' => true]]);
        $post = json_decode(@file_get_contents('http://127.0.0.1/?rest_route=/wp/v2/posts/%s', false, $ctx), true);
        if (($post['title']['rendered'] ?? '') === 'Restore check') echo 'served';
    """ % post_id
    wait_for(lambda: php(probe).stdout.strip() == "served", "the saved post over HTTP after restart")
    print(f"{starter}: verified site-owner authentication, MySQL TLS and the post served after restart.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("starter", choices=["app-service", "aks"])
    parser.add_argument("--openssl", default=shutil.which("openssl"), help="Path to OpenSSL when it is outside PATH")
    args = parser.parse_args()
    if not args.openssl:
        parser.error("OpenSSL is required to issue a temporary database TLS certificate.")
    with tempfile.TemporaryDirectory(prefix="wordpress-smoke-") as temp, ExitStack() as cleanup:
        smoke(args.starter, args.openssl, Path(temp), cleanup)
