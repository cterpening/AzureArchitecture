<?php
// CLI-only fixture mounted outside the web document root on disposable nodes.
define('CLI_SCRIPT', true);
require('/opt/moodle/config.php');
require_once($CFG->dirroot . '/course/lib.php');
require_once($CFG->libdir . '/filelib.php');
\core\session\manager::set_user(get_admin());

if ($argv[1] === 'prepare') {
    $course = create_course((object)[
        'fullname' => 'Shared storage proof', 'shortname' => 'shared-proof',
        'category' => $DB->get_field('course_categories', 'id', ['parent' => 0], MUST_EXIST),
        'visible' => 1,
    ]);
    set_config('enablewebservices', 1);
    $service = $DB->get_record('external_services', ['shortname' => 'moodle_mobile_app'], '*', MUST_EXIST);
    $service->enabled = 1;
    $service->uploadfiles = 1;
    $service->downloadfiles = 1;
    $DB->update_record('external_services', $service);
    $token = \core_external\util::generate_token(EXTERNAL_TOKEN_PERMANENT, $service, $USER->id, context_system::instance(), time() + 3600);
    echo json_encode(['course' => $course->id, 'token' => $token]);
} elseif ($argv[1] === 'publish') {
    $course = get_course((int)$argv[2]);
    $context = context_course::instance($course->id);
    file_save_draft_area_files((int)$argv[3], $context->id, 'course', 'overviewfiles', 0, ['maxfiles' => 1]);
    $file = get_file_storage()->get_file($context->id, 'course', 'overviewfiles', 0, '/', 'course-cover.png');
    if (!$file) {
        throw new RuntimeException('The uploaded file was not attached to the course.');
    }
    echo json_encode(['path' => "/webservice/pluginfile.php/{$context->id}/course/overviewfiles/course-cover.png", 'hash' => $file->get_contenthash()]);
} elseif ($argv[1] === 'read') {
    $course = get_course((int)$argv[2]);
    $context = context_course::instance($course->id);
    $file = get_file_storage()->get_file($context->id, 'course', 'overviewfiles', 0, '/', 'course-cover.png');
    echo json_encode(['course' => $course->shortname, 'sha256' => hash('sha256', $file->get_content())]);
} else {
    throw new InvalidArgumentException('Unknown fixture operation');
}
