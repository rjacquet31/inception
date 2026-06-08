#!/bin/bash
set -e

DB_PASSWORD=$(cat /run/secrets/db_password)
# credentials : WP_ADMIN_LOGIN, WP_ADMIN_PASSWORD, WP_ADMIN_EMAIL
set -a
. /run/secrets/credentials
set +a

cd /var/www/html

# Attendre que MariaDB réponde
until mariadb -h"${MYSQL_HOST}" -u"${MYSQL_USER}" -p"${DB_PASSWORD}" -e "SHOW DATABASES;" >/dev/null 2>&1; do
    echo "Waiting for MariaDB..."
    sleep 2
done

if [ ! -f wp-config.php ]; then
    wp core download --allow-root
    wp config create \
        --dbname="${MYSQL_DATABASE}" \
        --dbuser="${MYSQL_USER}" \
        --dbpass="${DB_PASSWORD}" \
        --dbhost="${MYSQL_HOST}" \
        --allow-root
    wp core install \
        --url="${WP_URL}" \
        --title="${WP_TITLE}" \
        --admin_user="${WP_ADMIN_LOGIN}" \
        --admin_password="${WP_ADMIN_PASSWORD}" \
        --admin_email="${WP_ADMIN_EMAIL}" \
        --skip-email \
        --allow-root
    wp user create "${WP_USER}" "${WP_USER_EMAIL}" \
        --role=author \
        --user_pass="GuestPass_2026!" \
        --allow-root
fi

chown -R www-data:www-data /var/www/html

exec "$@"
