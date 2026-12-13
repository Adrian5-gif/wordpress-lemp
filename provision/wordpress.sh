#!/bin/bash
# Instalo y configuro WordPress con WP-CLI, sin pasar por el asistente del navegador

# Si algún comando falla, el script se para
set -e

# Cargo las variables del .env (si no existe, uso el .env.example)
ENV_FILE=/vagrant/.env
[ -f "$ENV_FILE" ] || ENV_FILE=/vagrant/.env.example
set -a; source <(sed 's/\r$//' "$ENV_FILE"); set +a

WP_PATH=/var/www/wordpress

# Para no repetir siempre lo mismo: ejecuto WP-CLI sobre la carpeta de WordPress
wpcli() {
  wp --allow-root --path="$WP_PATH" "$@"
}

echo ">> Descargo WP-CLI"
curl -sSL -o /usr/local/bin/wp https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar
chmod +x /usr/local/bin/wp

echo ">> Descargo WordPress en español"
rm -rf "$WP_PATH"
mkdir -p "$WP_PATH"
# Pruebo primero con WP-CLI. Si todavía no está el paquete en español
# de la última versión, lo descargo de es.wordpress.org.
# Y si eso también falla, descargo el de inglés (el idioma lo pongo después).
if ! wpcli core download --locale="$WP_LOCALE"; then
  echo ">> WP-CLI no encuentra el paquete en español, lo descargo de es.wordpress.org"
  rm -rf "$WP_PATH"
  mkdir -p "$WP_PATH"
  if ! curl -fsSL "https://es.wordpress.org/latest-$WP_LOCALE.tar.gz" | tar -xz -C "$WP_PATH" --strip-components=1; then
    echo ">> Tampoco se ha podido, descargo WordPress en inglés"
    rm -rf "$WP_PATH"
    mkdir -p "$WP_PATH"
    wpcli core download
  fi
fi

echo ">> Creo el wp-config.php con los datos de la base de datos"
wpcli config create \
  --dbname="$DB_NAME" \
  --dbuser="$DB_USER" \
  --dbpass="$DB_PASSWORD" \
  --dbhost=localhost \
  --locale="$WP_LOCALE"

# Dejo la base de datos vacía por si el script se vuelve a ejecutar
wpcli db reset --yes

echo ">> Instalo WordPress"
wpcli core install \
  --url="$WP_URL" \
  --title="$WP_TITLE" \
  --admin_user="$WP_ADMIN_USER" \
  --admin_password="$WP_ADMIN_PASS" \
  --admin_email="$WP_ADMIN_EMAIL" \
  --skip-email

echo ">> Actualizo WordPress a la última versión, su base de datos y la traducción"
# El paquete en español a veces es de una versión anterior, así que lo actualizo
wpcli core update || true
wpcli core update-db
wpcli language core update || true

echo ">> Idioma, zona horaria y enlaces permanentes"
# Instalo el idioma por si WordPress se descargó en inglés (si ya está, no pasa nada)
wpcli language core install "$WP_LOCALE" || true
wpcli site switch-language "$WP_LOCALE"
# Me aseguro de que el idioma del sitio queda guardado en español
wpcli option update WPLANG "$WP_LOCALE"
wpcli option update timezone_string "$WP_TIMEZONE"
wpcli rewrite structure '/%postname%/'

echo ">> Instalo un tema distinto del que viene por defecto"
wpcli theme install "$WP_THEME" --activate

echo ">> Instalo y activo los plugins"
wpcli plugin install $WP_PLUGINS --activate

# Traducciones al español del tema y de los plugins (si no hay, sigo igual)
wpcli language theme install --all "$WP_LOCALE" || true
wpcli language plugin install --all "$WP_LOCALE" || true

echo ">> Creo los usuarios: editor, autor y colaborador"
wpcli user create "$WP_EDITOR_USER"  "$WP_EDITOR_EMAIL"  --role=editor      --user_pass="$WP_EDITOR_PASS"
wpcli user create "$WP_AUTHOR_USER"  "$WP_AUTHOR_EMAIL"  --role=author      --user_pass="$WP_AUTHOR_PASS"
wpcli user create "$WP_CONTRIB_USER" "$WP_CONTRIB_EMAIL" --role=contributor --user_pass="$WP_CONTRIB_PASS"

echo ">> Creo una página y dos entradas"
wpcli post create --post_type=page --post_status=publish \
  --post_title="Sobre mí" \
  --post_content="Soy Adrián Ríos, estudiante de 2º de ASIR. Este WordPress lo he montado con Vagrant, Nginx y WP-CLI."

wpcli post create --post_status=publish \
  --post_title="Mi primera entrada" \
  --post_content="Esta entrada la he creado desde un script con WP-CLI, sin entrar en el panel."

wpcli post create --post_status=publish \
  --post_title="Cómo he montado este WordPress" \
  --post_content="La máquina tiene Debian 12 con Nginx, PHP-FPM y MariaDB. Todo se instala solo con vagrant up."

echo ">> Pongo bien el propietario y los permisos"
chown -R www-data:www-data "$WP_PATH"
find "$WP_PATH" -type d -exec chmod 755 {} \;
find "$WP_PATH" -type f -exec chmod 644 {} \;
chmod 640 "$WP_PATH/wp-config.php"

echo ">> WordPress instalado"
