#!/bin/bash
# Pongo HTTPS en Nginx con un certificado autofirmado, redirección desde HTTP y HTTP/2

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

echo ">> Genero un certificado autofirmado para localhost (con SAN)"
mkdir -p /etc/nginx/ssl
# Solo lo creo si no existe, para no cambiarlo cada vez que repito el script
if [ ! -f /etc/nginx/ssl/localhost.crt ]; then
  openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/nginx/ssl/localhost.key \
    -out /etc/nginx/ssl/localhost.crt \
    -subj "/C=ES/ST=Badajoz/L=Merida/O=Adrian Rios/CN=localhost" \
    -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
fi
# La clave privada solo la puede leer root
chmod 600 /etc/nginx/ssl/localhost.key

echo ">> Cambio la configuración de Nginx por la de HTTPS"
PHP_VERSION=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
cp /vagrant/conf/wordpress-https.conf /etc/nginx/sites-available/wordpress
sed -i "s/PHP_VERSION/$PHP_VERSION/" /etc/nginx/sites-available/wordpress
nginx -t
systemctl reload nginx

echo ">> WordPress trabaja siempre por HTTPS"
wpcli option update home    "$WP_URL"
wpcli option update siteurl "$WP_URL"
wpcli config set FORCE_SSL_ADMIN true --raw

echo ">> HTTPS configurado"
