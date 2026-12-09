<?php
unset($CFG);
global $CFG;
$CFG = new stdClass();
$CFG->dbtype = 'mysqli';
$CFG->dblibrary = 'native';
$CFG->dbhost = getenv('MOODLE_DB_HOST');
$CFG->dbname = 'moodle';
$CFG->dbuser = getenv('MOODLE_DB_USER');
$password = file_get_contents('/run/secrets/moodle_db_password');
if ($password === false || trim($password) === '') {
    throw new RuntimeException('Database credential is unavailable');
}
$CFG->dbpass = rtrim($password, "\r\n");
$CFG->prefix = 'mdl_';
$CFG->dboptions = [
    'dbcollation' => 'utf8mb4_unicode_ci',
    'ssl' => 'verify-full',
];
$CFG->wwwroot = rtrim(getenv('MOODLE_WWWROOT'), '/');
$CFG->sslproxy = str_starts_with($CFG->wwwroot, 'https://');
$CFG->dataroot = '/var/moodledata';
$CFG->localcachedir = '/tmp/moodle-localcache';
$CFG->directorypermissions = 02770;
$CFG->session_handler_class = '\\core\\session\\database';
require_once(__DIR__ . '/lib/setup.php');
