# WordPress con pila LEMP en una máquina virtual

Práctica de Implantación de Aplicaciones Web (2º ASIR, IES Albarregas).

Autor: Adrián Ríos Mendoza

## Índice

1. [Introducción](#1-introducción)
2. [Qué hay en el repositorio](#2-qué-hay-en-el-repositorio)
3. [Cómo ponerlo en marcha](#3-cómo-ponerlo-en-marcha)
4. [Paso a paso](#4-paso-a-paso)
   - [4.1 La máquina virtual (Vagrantfile)](#41-la-máquina-virtual-vagrantfile)
   - [4.2 Las variables (.env)](#42-las-variables-env)
   - [4.3 La pila LEMP (lemp.sh)](#43-la-pila-lemp-lempsh)
   - [4.4 WordPress (wordpress.sh)](#44-wordpress-wordpresssh)
   - [4.5 HTTPS y HTTP/2 (https.sh)](#45-https-y-http2-httpssh)
   - [4.6 Seguridad (seguridad.sh)](#46-seguridad-seguridadsh)
   - [4.7 Auditoría con WPScan (wpscan.sh)](#47-auditoría-con-wpscan-wpscansh)
5. [Comprobaciones](#5-comprobaciones)
6. [Informe de la auditoría con WPScan](#6-informe-de-la-auditoría-con-wpscan)
7. [Problemas que me encontré y cómo los resolví](#7-problemas-que-me-encontré-y-cómo-los-resolví)
8. [Vídeo](#8-vídeo)
9. [Bibliografía](#9-bibliografía)

## 1. Introducción

En esta práctica he montado un WordPress sobre una pila LEMP: Linux (Debian 12), Nginx, MariaDB y PHP-FPM. Todo va en una sola máquina virtual que creo con Vagrant y VirtualBox en mi portátil.

La idea es que no haya que hacer nada a mano. Al clonar el repositorio y ejecutar `vagrant up`, la máquina se crea y unos scripts instalan todo solos: la pila LEMP, WordPress ya configurado, HTTPS con un certificado autofirmado, las medidas de seguridad y dos pasadas de WPScan, una antes de proteger el sitio y otra después, para comparar.

Desde mi portátil se entra a la web por `https://localhost:8443`. Si entro por `http://localhost:8080`, me manda solo a HTTPS.

## 2. Qué hay en el repositorio

```
wordpress-lemp/
├── Vagrantfile                  # Crea la máquina y lanza los scripts
├── .env.example                 # Variables con valores de ejemplo
├── .gitignore                   # Para no subir el .env ni la carpeta .vagrant
├── .gitattributes               # Para que los scripts mantengan los saltos de línea de Linux
├── provision/
│   ├── lemp.sh                  # Nginx, PHP-FPM y MariaDB
│   ├── wordpress.sh             # WordPress con WP-CLI
│   ├── https.sh                 # Certificado, HTTPS y HTTP/2
│   ├── seguridad.sh             # Refuerzo de seguridad
│   └── wpscan.sh                # Auditoría con WPScan
├── conf/
│   ├── wordpress-http.conf      # Sitio de Nginx solo con HTTP (el del principio)
│   ├── wordpress-https.conf     # Sitio de Nginx con HTTPS y HTTP/2
│   ├── seguridad-wordpress.conf # Reglas de seguridad de Nginx
│   └── ocultar-version.php      # Plugin obligatorio (mu-plugin) para ocultar información
├── video/
│   └── screencast.mp4           # Vídeo con las comprobaciones
├── auditoria/
│   ├── wpscan-antes.txt         # Resultado de WPScan antes del refuerzo
│   └── wpscan-despues.txt       # Resultado de WPScan después del refuerzo
└── img/                         # Capturas de este README
```

## 3. Cómo ponerlo en marcha

Hace falta tener instalados VirtualBox, Vagrant y Git. Yo lo he hecho desde PowerShell en Windows.

```powershell
git clone https://github.com/Adrian5-gif/wordpress-lemp.git
cd wordpress-lemp
Copy-Item .env.example .env
notepad .env
vagrant up
```

En el `.env` pongo mis contraseñas. Ese fichero no se sube a GitHub porque está en el `.gitignore`. Si alguien no crea el `.env`, los scripts usan el `.env.example` y funciona igual, pero con las contraseñas de ejemplo.

La primera vez tarda bastante, sobre todo por la instalación de WPScan. Cuando termina, la web está en `https://localhost:8443` y el panel en `https://localhost:8443/wp-admin`. El navegador avisa de que el certificado no es de confianza, y es normal, porque lo he firmado yo.

## 4. Paso a paso

### 4.1 La máquina virtual (Vagrantfile)

Uso la box de Debian 12 y llamo a la máquina `lempAdrianRios`. Redirijo dos puertos: el 8080 de mi portátil va al 80 de la máquina virtual (HTTP) y el 8443 va al 443 (HTTPS).

```ruby
config.vm.box = "debian/bookworm64"
config.vm.hostname = "lempAdrianRios"

config.vm.network "forwarded_port", guest: 80,  host: 8080
config.vm.network "forwarded_port", guest: 443, host: 8443
```

Los scripts se ejecutan en este orden. Les he puesto nombre para poder repetir solo uno si hace falta, por ejemplo con `vagrant provision --provision-with seguridad`.

```ruby
config.vm.provision "lemp",           type: "shell", path: "provision/lemp.sh"
config.vm.provision "wordpress",      type: "shell", path: "provision/wordpress.sh"
config.vm.provision "https",          type: "shell", path: "provision/https.sh"
config.vm.provision "wpscan-antes",   type: "shell", path: "provision/wpscan.sh", args: "antes"
config.vm.provision "seguridad",      type: "shell", path: "provision/seguridad.sh"
config.vm.provision "wpscan-despues", type: "shell", path: "provision/wpscan.sh", args: "despues"
```

El primer WPScan va antes de la seguridad y el segundo después. Así se ve lo que cambia.

![Estado de la máquina y hostname](img/01-estado-maquina.png)

### 4.2 Las variables (.env)

Todo lo que puede cambiar (nombre de la base de datos, usuarios, contraseñas, tema, plugins...) está en el `.env`. En el repositorio solo subo el `.env.example`, con contraseñas de ejemplo que no son las mías.

```bash
DB_NAME=wordpress
DB_USER=wp_user
DB_PASSWORD=CambiaEstaClave_BD1

WP_URL=https://localhost:8443
WP_TITLE="Blog de Adrián Ríos"
WP_LOCALE=es_ES
WP_TIMEZONE=Europe/Madrid
WP_THEME=astra
WP_PLUGINS="classic-widgets duplicate-post"

WP_ADMIN_USER=adrian_admin
```

Cada script carga el `.env` al empezar. Si no existe, carga el `.env.example`. El `sed` quita los saltos de línea de Windows por si el fichero se ha editado con el Bloc de notas.

```bash
ENV_FILE=/vagrant/.env
[ -f "$ENV_FILE" ] || ENV_FILE=/vagrant/.env.example
set -a; source <(sed 's/\r$//' "$ENV_FILE"); set +a
```

### 4.3 La pila LEMP (lemp.sh)

Instalo Nginx, MariaDB, PHP-FPM y las extensiones de PHP que necesita WordPress.

```bash
apt-get install -y nginx mariadb-server curl unzip \
  php-cli \
  php-fpm php-mysql php-curl php-gd php-intl php-mbstring \
  php-xml php-zip php-imagick php-bcmath
```

MariaDB solo escucha en `127.0.0.1`, así que desde fuera de la máquina no se puede llegar a la base de datos. Creo la base de datos `wordpress` y un usuario que solo tiene permisos sobre ella.

```bash
sed -i "s/^bind-address.*/bind-address = 127.0.0.1/" /etc/mysql/mariadb.conf.d/50-server.cnf

mysql -u root <<EOF
CREATE DATABASE IF NOT EXISTS $DB_NAME CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASSWORD';
GRANT ALL PRIVILEGES ON $DB_NAME.* TO '$DB_USER'@'localhost';
FLUSH PRIVILEGES;
EOF
```

Para poder subir archivos grandes, subo el límite de PHP a 64 MB. En Nginx también lo pongo, con `client_max_body_size 64m;`, porque si no, Nginx corta la subida antes de que llegue a PHP.

```bash
sed -i "s/^upload_max_filesize.*/upload_max_filesize = 64M/" "$PHP_INI"
sed -i "s/^post_max_size.*/post_max_size = 64M/"             "$PHP_INI"
```

Al final copio el sitio de Nginx `conf/wordpress-http.conf`, quito el sitio por defecto y compruebo la configuración con `nginx -t` antes de recargar.

Aquí se ven los tres servicios funcionando y los puertos. Nginx escucha en el 80, el 443 y el 8443, y MariaDB solo en `127.0.0.1:3306`.

![Servicios activos](img/02-servicios.png)

![Puertos con ss -tlnp](img/03-puertos.png)

### 4.4 WordPress (wordpress.sh)

Todo lo hago con WP-CLI, la herramienta de WordPress para la terminal. Primero la descargo:

```bash
curl -sSL -o /usr/local/bin/wp https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar
chmod +x /usr/local/bin/wp
```

Después descargo WordPress en español, creo el `wp-config.php` y lo instalo. El título lleva mi nombre y el administrador se llama `adrian_admin`, no `admin`.

```bash
wpcli core download --locale="$WP_LOCALE"
wpcli config create --dbname="$DB_NAME" --dbuser="$DB_USER" --dbpass="$DB_PASSWORD" --locale="$WP_LOCALE"
wpcli core install --url="$WP_URL" --title="$WP_TITLE" \
  --admin_user="$WP_ADMIN_USER" --admin_password="$WP_ADMIN_PASS" \
  --admin_email="$WP_ADMIN_EMAIL" --skip-email
```

Lo actualizo a la última versión y dejo el idioma en español. Pongo la zona horaria de Madrid y los enlaces permanentes con el nombre de la entrada.

```bash
wpcli core update || true
wpcli core update-db
wpcli language core update || true
wpcli site switch-language "$WP_LOCALE"
wpcli option update WPLANG "$WP_LOCALE"

wpcli option update timezone_string "$WP_TIMEZONE"
wpcli rewrite structure '/%postname%/'
```

Instalo el tema Astra y dos plugins, Classic Widgets y Duplicate Post.

```bash
wpcli theme install "$WP_THEME" --activate
wpcli plugin install $WP_PLUGINS --activate
```

Creo tres usuarios más, uno por cada rol que pide la práctica: editor, autor y colaborador. También creo una página ("Sobre mí") y dos entradas.

```bash
wpcli user create "$WP_EDITOR_USER"  "$WP_EDITOR_EMAIL"  --role=editor      --user_pass="$WP_EDITOR_PASS"
wpcli user create "$WP_AUTHOR_USER"  "$WP_AUTHOR_EMAIL"  --role=author      --user_pass="$WP_AUTHOR_PASS"
wpcli user create "$WP_CONTRIB_USER" "$WP_CONTRIB_EMAIL" --role=contributor --user_pass="$WP_CONTRIB_PASS"
```

Para terminar, dejo los permisos como pide el enunciado: carpetas 755, ficheros 644 y el `wp-config.php` 640, para que no lo pueda leer cualquier usuario de la máquina.

```bash
chown -R www-data:www-data "$WP_PATH"
find "$WP_PATH" -type d -exec chmod 755 {} \;
find "$WP_PATH" -type f -exec chmod 644 {} \;
chmod 640 "$WP_PATH/wp-config.php"
```

Dentro de la máquina virtual compruebo los usuarios y los plugins:

![wp user list](img/04-wp-user-list.png)

![wp plugin list](img/05-wp-plugin-list.png)

En la lista de plugins sale también `ocultar-version` como must-use. Es el que pongo en el paso de seguridad. Akismet y Hello Dolly vienen con WordPress y están desactivados.

### 4.5 HTTPS y HTTP/2 (https.sh)

Genero un certificado autofirmado para `localhost`. Lo importante es el SAN (nombre alternativo del sujeto), porque los navegadores de ahora miran el SAN y no el CN. Solo lo creo si no existe, para que no cambie cada vez que repito el script.

```bash
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/nginx/ssl/localhost.key \
  -out /etc/nginx/ssl/localhost.crt \
  -subj "/C=ES/ST=Badajoz/L=Merida/O=Adrian Rios/CN=localhost" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
```

Luego cambio el sitio de Nginx por `conf/wordpress-https.conf`. El bloque del puerto 80 solo sirve para redirigir a HTTPS. El otro bloque usa SSL y HTTP/2.

```nginx
server {
    listen 80;
    server_name localhost;
    return 301 https://$host:8443$request_uri;
}

server {
    listen 443 ssl http2;
    listen 8443 ssl http2;
    server_name localhost;

    ssl_certificate     /etc/nginx/ssl/localhost.crt;
    ssl_certificate_key /etc/nginx/ssl/localhost.key;
    ssl_protocols TLSv1.2 TLSv1.3;

    client_max_body_size 64m;
    absolute_redirect off;
    ...
}
```

Escucho también en el 8443 dentro de la máquina porque WPScan se ejecuta desde dentro y usa la misma dirección que yo, `https://localhost:8443`. Lo de `absolute_redirect off` lo explico en los problemas.

Por último le digo a WordPress que su dirección es la de HTTPS y obligo a usar HTTPS en el panel. Así no hay contenido mixto (cosas cargadas por HTTP dentro de una página HTTPS).

```bash
wpcli option update home    "$WP_URL"
wpcli option update siteurl "$WP_URL"
wpcli config set FORCE_SSL_ADMIN true --raw
```

### 4.6 Seguridad (seguridad.sh)

Estas son las medidas que aplico:

1. Prohíbo editar temas y plugins desde el panel. Si alguien entra con una cuenta de administrador, no puede meter código desde ahí.

   ```bash
   wpcli config set DISALLOW_FILE_EDIT true --raw
   ```

2. Oculto la versión de Nginx (`server_tokens off`) y la de PHP (`expose_php = Off`).

3. Oculto la versión de WordPress con un mu-plugin, que es un plugin que no se puede desactivar desde el panel (`conf/ocultar-version.php`). Quita la etiqueta "generator" y el `?ver=` de los CSS y JS. Además, a quien no ha iniciado sesión no le enseña la lista de usuarios de la API REST ni del sitemap.

4. Borro `readme.html`, `license.txt`, `licencia.txt` y `wp-config-sample.php`, que solo dan información. En Nginx los bloqueo también, por si vuelven a aparecer al actualizar WordPress.

5. Bloqueo XML-RPC, que se usa mucho para ataques de fuerza bruta, y las URL `?author=1`, `?author=2`..., que sirven para sacar los nombres de usuario. Está en `conf/seguridad-wordpress.conf`:

   ```nginx
   location ~* ^/(readme\.html|license\.txt|licencia\.txt|wp-config-sample\.php)$ {
       return 404;
   }

   location = /xmlrpc.php {
       return 403;
   }

   if ($args ~* "(^|&)author=[0-9]+") {
       return 403;
   }
   ```

6. Limito los intentos de inicio de sesión con el plugin Limit Login Attempts Reloaded.

   ```bash
   wpcli plugin install limit-login-attempts-reloaded --activate --force
   ```

7. Al final vuelvo a poner los permisos, porque al copiar ficheros nuevos pueden cambiar.

En el panel ya no aparecen los editores de temas y de plugins:

![Sin editor de archivos](img/11-sin-editor.png)

Y el `readme.html` da error 404:

![readme.html da error](img/12-readme-error.png)

### 4.7 Auditoría con WPScan (wpscan.sh)

WPScan es una herramienta que analiza un WordPress desde fuera, como lo haría un atacante. Lo instalo con Ruby dentro de la máquina virtual, solo la primera vez:

```bash
apt-get install -y ruby ruby-dev build-essential libcurl4-openssl-dev zlib1g-dev liblzma-dev
gem install wpscan --no-document
```

El script recibe `antes` o `despues` y guarda el resultado en la carpeta `auditoria/`. Esa carpeta es la del proyecto, así que el resultado aparece también en mi portátil.

```bash
sudo -u vagrant -H wpscan \
  --url "$WP_URL" \
  --disable-tls-checks \
  --clear-cache \
  --enumerate u,vp,vt \
  --format cli-no-colour \
  --output "/vagrant/auditoria/wpscan-$FASE.txt" \
  $API || true
```

Pongo `--disable-tls-checks` porque el certificado es autofirmado. `--enumerate u,vp,vt` busca usuarios, plugins vulnerables y temas vulnerables. Pongo `|| true` porque WPScan termina con error cuando encuentra algo, y si no, se pararía el `vagrant up`.

![WPScan antes](img/13-wpscan-antes.png)

![WPScan después](img/14-wpscan-despues.png)

## 5. Comprobaciones

Al entrar por HTTP (`http://localhost:8080`), Nginx contesta con un 301 y me manda a `https://localhost:8443/`:

![Redirección de HTTP a HTTPS](img/06-redireccion.png)

Datos del certificado en el navegador. Está emitido para `localhost`, a nombre de "Adrian Rios", y en el nombre alternativo del sujeto salen `localhost` y `127.0.0.1`:

![Certificado](img/07-certificado.png)

![SAN del certificado](img/07b-certificado-san.png)

La web con mi nombre en el título:

![WordPress personalizado](img/08-wordpress.png)

En las herramientas de desarrollo del navegador (pestaña Red, columna Protocolo) se ve `h2`, que es HTTP/2:

![HTTP/2](img/09-http2.png)

Con el usuario `colaborador1` no puedo publicar. Solo me deja enviar la entrada para revisión:

![Colaborador](img/10-colaborador.png)

Subida de una foto de más de 2 MB. WordPress hace copias más pequeñas de las fotos muy grandes, por eso en el panel sale una de 920 KB. Dentro de la máquina virtual se ve que el original, `IMG_3632.jpeg`, pesa 5,5 MB y se ha subido entero:

![Subida de imagen](img/15-subida-imagen.png)

![Archivo en el servidor](img/15b-archivo-en-servidor.png)

## 6. Informe de la auditoría con WPScan

Los dos informes completos están en `auditoria/wpscan-antes.txt` y `auditoria/wpscan-despues.txt`. No he usado token de la API de wpscan.com, así que WPScan no ha consultado su base de datos de vulnerabilidades. Lo que compara es lo que se ve desde fuera.

| Hallazgo | Riesgo | Medida aplicada | Resultado después |
|---|---|---|---|
| Se ve la versión del servidor (`nginx/1.22.1`) | Medio. Con la versión, un atacante busca fallos conocidos de esa versión | `server_tokens off` en Nginx y `expose_php = Off` en PHP | Solo sale `nginx`, sin versión |
| Se detecta la versión de WordPress (7.1) por el RSS | Alto. WPScan la marcaba como insegura | mu-plugin que quita el "generator" y el `?ver=`, borrado de `readme.html` y actualización a la última versión | "The WordPress version could not be detected" |
| `readme.html` accesible | Bajo. También da la versión | Borro el fichero y Nginx devuelve 404 | Ya no aparece |
| XML-RPC activado | Alto. Permite probar muchas contraseñas en una sola petición | Nginx devuelve 403 en `/xmlrpc.php` | Ya no aparece |
| Se sacan los 4 usuarios (`adrian_admin`, `editor1`, `autor1`, `colaborador1`) por la API REST, el sitemap y `?author=N` | Alto. Con el nombre de usuario solo falta la contraseña | Bloqueo `?author=N` en Nginx, oculto los usuarios de la API REST y del sitemap a quien no ha iniciado sesión | Solo sale `adrian_admin` (por el autor de las entradas). Lo dejo cubierto con una contraseña fuerte y el límite de intentos de inicio de sesión |
| WP-Cron externo activado | Bajo | No lo cambio, porque WordPress lo usa para las tareas programadas | Sigue apareciendo |
| `robots.txt` encontrado | Informativo | Ninguna, es normal en cualquier web | Sigue apareciendo |
| Se ve el tema (Astra 4.14.4) | Bajo. El tema siempre se ve en el código de la página | Lo tengo actualizado | Sigue apareciendo |
| (Solo después) Carpeta `mu-plugins` | Informativo | Es mi propio plugin de seguridad | No supone riesgo |

Además de lo que mide WPScan, he aplicado otras medidas que no se ven desde fuera: el editor de archivos desactivado, el límite de intentos de inicio de sesión, los permisos de los ficheros y MariaDB escuchando solo en la propia máquina.

## 7. Problemas que me encontré y cómo los resolví

**El clon acabó en otra carpeta.** Abrí CMD como administrador y no me reconocía `cd ~\Documents` ni `Copy-Item`, así que el repositorio se clonó en `C:\Windows\System32`. Lo borré de ahí y lo hice todo desde PowerShell normal, dentro de Documentos. Además, al descomprimir el zip del proyecto me quedaron carpetas metidas unas dentro de otras, y tuve que mover los ficheros a la carpeta buena con `Move-Item`.

**`The requested locale (es_ES) was not found`.** WP-CLI no conseguía descargar WordPress en español. Añadí un plan B en `wordpress.sh`: si falla, lo descargo directamente de `es.wordpress.org`, y si eso también falla, lo descargo en inglés para que no se pare la instalación.

**Contact Form 7 no se instalaba.** Al principio uno de los plugins era Contact Form 7, pero la última versión necesita PHP 8.3 y Debian 12 trae PHP 8.2. Lo cambié por Classic Widgets en el `.env` y en el `.env.example`.

**WPScan daba el mismo resultado antes y después.** El segundo escaneo seguía enseñando la versión de Nginx y el `readme.html`, aunque ya los había quitado. Vi que en el informe ponía "Cached Requests": WPScan guarda las respuestas unos minutos y estaba reutilizando las del primer escaneo. Lo solucioné añadiendo `--clear-cache`. Aproveché también para ocultar los usuarios de la API REST y del sitemap, porque seguían saliendo.

**Al entrar en `/wp-admin` me mandaba a `https://localhost/wp-admin/`, sin el puerto.** Daba `ERR_CONNECTION_REFUSED`. Cuando Nginx redirige de `/wp-admin` a `/wp-admin/`, pone el puerto en el que escucha (443), pero desde mi portátil hay que entrar por el 8443. Con `absolute_redirect off;` Nginx redirige sin poner el puerto, y el navegador se queda en el 8443. Repetí solo ese paso con `vagrant provision --provision-with https`.

**WordPress se actualizó solo y el panel se puso en inglés.** WordPress se actualizó de la 7.1 a la 7.2. Primero salió la página de "Mantenimiento" y después la de "Database Update Required". Lo arreglé desde la máquina virtual con `wp core update-db` y `wp language core update`. El panel siguió en inglés porque faltaba la opción `WPLANG`, y lo solucioné con `wp site switch-language es_ES`. Después metí todos estos comandos en `wordpress.sh` para que, en una instalación nueva, WordPress ya salga actualizado y en español.

**El navegador avisa de que la conexión no es privada.** No es un fallo: el certificado es autofirmado y ninguna autoridad lo reconoce. En Opera GX lo acepto desde la opción para continuar de todas formas.

## 8. Vídeo

En el vídeo enseño, por este orden, todas las comprobaciones que pide la práctica:

[Ver el vídeo de la práctica](video/screencast.mp4)

El vídeo está en la carpeta `video/` del repositorio. Al abrirlo en GitHub, si no se reproduce directamente, se puede descargar con el botón de descarga.

## 9. Bibliografía

- Material de clase de IAW, IES Albarregas.
- Documentación de Vagrant, provisionamiento con shell: https://developer.hashicorp.com/vagrant/docs/provisioning/shell
- Instalación de WP-CLI: https://make.wordpress.org/cli/handbook/guides/installing/
- Comandos de WP-CLI: https://developer.wordpress.org/cli/commands/
- Documentación de Nginx, módulo core (`server_tokens`, `absolute_redirect`, `client_max_body_size`): https://nginx.org/en/docs/http/ngx_http_core_module.html
- Documentación de Nginx, módulo HTTP/2: https://nginx.org/en/docs/http/ngx_http_v2_module.html
- Página del comando `openssl req`: https://docs.openssl.org/3.0/man1/openssl-req/
- Seguridad de WordPress (hardening): https://developer.wordpress.org/advanced-administration/security/hardening/
- WPScan: https://github.com/wpscanteam/wpscan
- Plugin Limit Login Attempts Reloaded: https://wordpress.org/plugins/limit-login-attempts-reloaded/

### Uso de inteligencia artificial

He usado Claude (de Anthropic) entre el 11 y el 13 de diciembre de 2026. Me ayudó a preparar los scripts de aprovisionamiento y los ficheros de configuración, a entender y resolver los errores que me fueron saliendo (los del apartado 7) y a redactar este README. Todo lo he ejecutado y comprobado yo en mi portátil, y las capturas son de mi máquina virtual.
