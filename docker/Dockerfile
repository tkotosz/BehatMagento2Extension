# Development image for this extension: PHP command line with Composer and the PHP extensions Magento needs.
# The PHP version is a build argument, so the tests can run on every PHP version a supported Magento line runs on.
ARG PHP_VERSION=8.5
FROM php:${PHP_VERSION}-cli

COPY --from=mlocati/php-extension-installer:2 /usr/bin/install-php-extensions /usr/local/bin/
RUN install-php-extensions bcmath ftp gd intl pdo_mysql soap sockets xsl zip \
    && apt-get update \
    && apt-get install -y --no-install-recommends git unzip \
    && rm -rf /var/lib/apt/lists/* \
    && echo 'memory_limit = -1' > /usr/local/etc/php/conf.d/memory-limit.ini

COPY --from=composer:2.10 /usr/bin/composer /usr/bin/composer

# The container runs as the host user (see docker-compose.yml): give Composer a writable home
ENV COMPOSER_HOME=/tmp/composer

WORKDIR /app
