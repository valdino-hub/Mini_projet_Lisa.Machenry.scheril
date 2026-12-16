FROM php:8.4-apache
RUN apk add --no-cache postgresql-dev 2>/dev/null || (apt-get update && apt-get install -y --no-install-recommends libpq-dev && rm -rf /var/lib/apt/lists/*)
RUN docker-php-ext-install pdo_pgsql
COPY . /var/www/html/api/
RUN chown -R www-data:www-data /var/www/html/api