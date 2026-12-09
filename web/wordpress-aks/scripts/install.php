<?php
define('WP_INSTALLING', true);
$site = parse_url(getenv('WORDPRESS_SITE_URL'));
$_SERVER['HTTPS'] = 'on';
$_SERVER['HTTP_HOST'] = $site['host'];
$_SERVER['SERVER_NAME'] = $site['host'];
$_SERVER['REQUEST_URI'] = '/';
require '/var/www/html/wp-load.php';
require_once ABSPATH . 'wp-admin/includes/upgrade.php';
if (is_blog_installed()) {
    fwrite(STDOUT, "WordPress is already installed.\n");
    exit(0);
}
$owner = json_decode(stream_get_contents(STDIN), true, flags: JSON_THROW_ON_ERROR);
$result = wp_install($owner['title'], $owner['user'], $owner['email'], false, '', $owner['password']);
if (is_wp_error($result) || !is_blog_installed()) {
    fwrite(STDERR, "WordPress installation failed.\n");
    exit(1);
}
fwrite(STDOUT, "WordPress installed.\n");
