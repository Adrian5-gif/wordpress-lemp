#!/bin/bash
# Refuerzo la seguridad de WordPress, Nginx y PHP

# Si algún comando falla, el script se para
set -e

# Cargo las variables del .env (si no existe, uso el .env.example)
ENV_FILE=/vagrant/.env
[ -f "$ENV_FILE" ] || ENV_FILE=/vagrant/.env.example
set -a; source <(sed 's/\r$//' "$ENV_FILE"); set +a

WP_PATH=/var/www/wordpress
wpcli() {
  wp --allow-root --path="$WP_PATH" "$@"
}

echo ">> Prohíbo editar temas y plugins desde el panel"
wpcli config set DISALLOW_FILE_EDIT true --raw

echo ">> Oculto la versión de Nginx"
sed -i "s/^\s*#\?\s*server_tokens.*/\tserver_tokens off;/" /etc/nginx/nginx.conf

echo ">> Oculto la versión de PHP"
PHP_VERSION=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
sed -i "s/^expose_php.*/expose_php = Off/" "/etc/php/$PHP_VERSION/fpm/php.ini"
systemctl restart "php$PHP_VERSION-fpm"

echo ">> Oculto la versión de WordPress y los usuarios con un plugin obligatorio (mu-plugin)"
mkdir -p "$WP_PATH/wp-content/mu-plugins"
cp /vagrant/conf/ocultar-version.php "$WP_PATH/wp-content/mu-plugins/ocultar-version.php"

echo ">> Borro los ficheros que dan información que no hace falta"
rm -f "$WP_PATH/readme.html" \
      "$WP_PATH/license.txt" \
      "$WP_PATH/licencia.txt" \
      "$WP_PATH/wp-config-sample.php"

echo ">> Añado las reglas de seguridad de Nginx"
cp /vagrant/conf/seguridad-wordpress.conf /etc/nginx/snippets/seguridad-wordpress.conf
nginx -t
systemctl reload nginx

echo ">> Limito los intentos de inicio de sesión con un plugin"
wpcli plugin install limit-login-attempts-reloaded --activate --force
wpcli language plugin install limit-login-attempts-reloaded "$WP_LOCALE" || true

echo ">> Vuelvo a poner bien el propietario y los permisos"
chown -R www-data:www-data "$WP_PATH"
find "$WP_PATH" -type d -exec chmod 755 {} \;
find "$WP_PATH" -type f -exec chmod 644 {} \;
chmod 640 "$WP_PATH/wp-config.php"

echo ">> Seguridad reforzada"
