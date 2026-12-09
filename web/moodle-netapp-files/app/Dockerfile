# syntax=docker/dockerfile:1
FROM php:8.4-apache-bookworm@sha256:4920870fe522bc33b79781364545992d5a2c7f2a80ae06ff3ac657c486f2b8fb

ADD --checksum=sha256:2f9a863fcf606b8180893334724f6bd5cb1581fbbe168d433432334d250b3161 https://github.com/mlocati/docker-php-extension-installer/releases/download/2.13.4/install-php-extensions /tmp/install-php-extensions
RUN chmod 755 /tmp/install-php-extensions && IPE_PROCESSOR_COUNT=3 /tmp/install-php-extensions mysqli intl gd zip soap opcache && rm /tmp/install-php-extensions

ADD --checksum=sha256:69ba3599264548129277efa3cc1a728c866d05e6ed67d810b4c04f2986b6d9ce https://packaging.moodle.org/stable503/moodle-5.3.2.tgz /tmp/moodle.tgz
RUN mkdir -p /opt/moodle /var/moodledata \
    && tar -xzf /tmp/moodle.tgz --strip-components=1 -C /opt/moodle \
    && rm /tmp/moodle.tgz \
    && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && printf 'max_input_vars=5000\nmemory_limit=256M\nexpose_php=Off\n' > "$PHP_INI_DIR/conf.d/moodle.ini" \
    && chown www-data:www-data /var/moodledata
COPY site.conf /etc/apache2/sites-available/000-default.conf
COPY config.php /opt/moodle/config.php
WORKDIR /opt/moodle
