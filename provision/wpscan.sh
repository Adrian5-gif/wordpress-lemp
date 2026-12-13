#!/bin/bash
# Paso WPScan contra mi WordPress y guardo el resultado.
# Se ejecuta dos veces: "antes" y "despues" del refuerzo de seguridad.

# Si algún comando falla, el script se para
set -e

# Cargo las variables del .env (si no existe, uso el .env.example)
ENV_FILE=/vagrant/.env
[ -f "$ENV_FILE" ] || ENV_FILE=/vagrant/.env.example
set -a; source <(sed 's/\r$//' "$ENV_FILE"); set +a
export DEBIAN_FRONTEND=noninteractive

FASE=$1   # antes o despues

# WPScan solo hace falta instalarlo la primera vez
if ! command -v wpscan > /dev/null; then
  echo ">> Instalo WPScan (tarda unos minutos)"
  apt-get update
  apt-get install -y ruby ruby-dev build-essential libcurl4-openssl-dev zlib1g-dev liblzma-dev
  gem install wpscan --no-document
fi

# Los resultados se guardan en la carpeta del proyecto, para tenerlos también en mi portátil
mkdir -p /vagrant/auditoria

# Si hay token de wpscan.com, lo uso
API=""
if [ -n "$WPSCAN_API_TOKEN" ]; then
  API="--api-token $WPSCAN_API_TOKEN"
fi

echo ">> Paso WPScan ($FASE del refuerzo)"
# Lo ejecuto con el usuario vagrant (no hace falta root).
# Con --clear-cache borro la caché de WPScan, para que no reutilice respuestas del escaneo anterior.
# WPScan devuelve error cuando encuentra algo, por eso pongo "|| true".
sudo -u vagrant -H wpscan --update || true
sudo -u vagrant -H wpscan \
  --url "$WP_URL" \
  --disable-tls-checks \
  --clear-cache \
  --enumerate u,vp,vt \
  --format cli-no-colour \
  --output "/vagrant/auditoria/wpscan-$FASE.txt" \
  $API || true

echo ">> Resultado guardado en auditoria/wpscan-$FASE.txt"
