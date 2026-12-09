<?php
// Mounted from a ConfigMap. Credentials are read from the pod's Key Vault CSI volume.
function wordpress_mounted_secret(string $name): string {
    $value = file_get_contents('/mnt/wordpress/' . $name);
    if ($value === false || trim($value) === '') {
        throw new RuntimeException('A required WordPress secret was unavailable.');
    }
    return rtrim($value, "\r\n");
}

define('DB_NAME', 'wordpress');
define('DB_USER', 'wpapp');
define('DB_HOST', getenv('WORDPRESS_DB_HOST'));
define('DB_PASSWORD', wordpress_mounted_secret('wordpress-db-password'));
define('DB_CHARSET', 'utf8mb4');
define('DB_COLLATE', '');
define('MYSQL_CLIENT_FLAGS', MYSQLI_CLIENT_SSL);

$signingSecret = wordpress_mounted_secret('wordpress-signing-secret');
if (strlen($signingSecret) < 32) {
    throw new RuntimeException('WordPress needs a strong shared signing secret.');
}
foreach (['AUTH_KEY', 'SECURE_AUTH_KEY', 'LOGGED_IN_KEY', 'NONCE_KEY',
          'AUTH_SALT', 'SECURE_AUTH_SALT', 'LOGGED_IN_SALT', 'NONCE_SALT'] as $purpose) {
    define($purpose, hash_hmac('sha512', $purpose, $signingSecret));
}
unset($signingSecret);

define('WP_HOME', getenv('WORDPRESS_SITE_URL'));
define('WP_SITEURL', WP_HOME);
define('FORCE_SSL_ADMIN', true);
define('DISALLOW_FILE_MODS', true);
if (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https') {
    $_SERVER['HTTPS'] = 'on';
}
$table_prefix = 'wp_';
if (!defined('ABSPATH')) {
    define('ABSPATH', __DIR__ . '/');
}
require_once ABSPATH . 'wp-settings.php';
