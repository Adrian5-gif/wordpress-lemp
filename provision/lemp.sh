#!/bin/bash
# Instalo la pila LEMP: Nginx, PHP-FPM y MariaDB

# Si algún comando falla, el script se para
set -e

# Cargo las variables del .env (si no existe, uso el .env.example)
ENV_FILE=/vagrant/.env
[ -f "$ENV_FILE" ] || ENV_FILE=/vagrant/.env.example
set -a; source <(sed 's/\r$//' "$ENV_FILE"); set +a

# Para que apt no haga preguntas
export DEBIAN_FRONTEND=noninteractive

echo ">> Instalo Nginx, MariaDB, PHP-FPM y las extensiones de PHP que necesita WordPress"
apt-get update
apt-get install -y nginx mariadb-server curl unzip \
  php-cli \
  php-fpm php-mysql php-curl php-gd php-intl php-mbstring \
  php-xml php-zip php-imagick php-bcmath

echo ">> MariaDB solo escucha en la propia máquina (127.0.0.1)"
sed -i "s/^bind-address.*/bind-address = 127.0.0.1/" /etc/mysql/mariadb.conf.d/50-server.cnf
systemctl restart mariadb

echo ">> Creo la base de datos y un usuario con permisos solo sobre ella"
mysql -u root <<EOF
CREATE DATABASE IF NOT EXISTS $DB_NAME CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASSWORD';
ALTER USER '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASSWORD';
GRANT ALL PRIVILEGES ON $DB_NAME.* TO '$DB_USER'@'localhost';
FLUSH PRIVILEGES;
EOF

echo ">> Subo el tamaño máximo de subida de ficheros de PHP a 64 MB"
PHP_VERSION=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
PHP_INI=/etc/php/$PHP_VERSION/fpm/php.ini
sed -i "s/^upload_max_filesize.*/upload_max_filesize = 64M/" "$PHP_INI"
sed -i "s/^post_max_size.*/post_max_size = 64M/"             "$PHP_INI"
sed -i "s/^memory_limit.*/memory_limit = 256M/"              "$PHP_INI"
systemctl restart "php$PHP_VERSION-fpm"

echo ">> Configuro Nginx para WordPress (de momento solo por HTTP)"
mkdir -p /var/www/wordpress
cp /vagrant/conf/wordpress-http.conf /etc/nginx/sites-available/wordpress
sed -i "s/PHP_VERSION/$PHP_VERSION/" /etc/nginx/sites-available/wordpress
ln -sf /etc/nginx/sites-available/wordpress /etc/nginx/sites-enabled/wordpress
rm -f /etc/nginx/sites-enabled/default

# Compruebo que la configuración está bien antes de recargar
nginx -t
systemctl reload nginx

echo ">> Pila LEMP instalada"
