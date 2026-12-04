#!/usr/bin/env bash

set -e

# scripts/00-update.sh
cat <<EOF
Updating system packages...
This could take some minutes

EOF

# stop prompts
sed -i 's/#$nrconf{restart} = '"'"'i'"'"';/$nrconf{restart} = '"'"'a'"'"';/g' /etc/needrestart/needrestart.conf || true

update() {
    DEBIAN_FRONTEND=noninteractive apt-get update -y -qq >/dev/null
    apt-get upgrade -qq -y >/dev/null
}
update
apt-get install -qq -y ca-certificates apt-transport-https software-properties-common
apt-get install -qq -y mysql-server
apt-get install -qq -y ffmpeg
apt-get install -qq -y libimage-exiftool-perl
apt-get install -qq -y exiftran
apt-get install -qq -y python3-certbot-apache unzip
apt-get install -qq -y redis-server
# PHP from Ubuntu repositories (unversioned meta-packages)
apt-get install -qq -y apache2 libapache2-mod-php
apt-get install -qq -y php
apt-get install -qq -y php-bcmath
apt-get install -qq -y php-common
apt-get install -qq -y php-cli
apt-get install -qq -y php-curl
apt-get install -qq -y php-gd
apt-get install -qq -y php-imagick
apt-get install -qq -y php-intl
apt-get install -qq -y php-mbstring
apt-get install -qq -y php-mysql
apt-get install -qq -y php-xml
apt-get install -qq -y php-xmlrpc
apt-get install -qq -y php-zip
apt-get install -qq -y php-redis

# libvips (mirrors chevereto/docker 5.0)
LIBVIPS=8.18.7
if [ "$(vips --version 2>/dev/null)" != "vips-${LIBVIPS}" ]; then
    echo "Building libvips ${LIBVIPS}"
    LIBVIPS_DEPS=""
    for p in build-essential pkg-config curl xz-utils meson ninja-build \
        libglib2.0-dev libexpat1-dev libexif-dev libspng-dev libcgif-dev \
        libimagequant-dev libhwy-dev libffi-dev libjpeg-dev libpng-dev \
        libwebp-dev libheif-dev libjxl-dev liblcms2-dev; do
        if apt-cache policy "$p" 2>/dev/null | grep -q 'Candidate: [^(]'; then
            LIBVIPS_DEPS="$LIBVIPS_DEPS $p"
        fi
    done
    for p in libmagickcore-7.q16-dev libmagickcore-6.q16-dev; do
        if apt-cache policy "$p" 2>/dev/null | grep -q 'Candidate: [^(]'; then
            LIBVIPS_DEPS="$LIBVIPS_DEPS $p"
            break
        fi
    done
    apt-get install -qq -y $LIBVIPS_DEPS
    LIBVIPS_SRC=$(mktemp -d)
    curl -fsSL "https://github.com/libvips/libvips/releases/download/v${LIBVIPS}/vips-${LIBVIPS}.tar.xz" | tar -xJ -C "$LIBVIPS_SRC"
    (
        cd "$LIBVIPS_SRC/vips-${LIBVIPS}"
        meson setup build \
            --prefix=/usr/local \
            --libdir=lib \
            --buildtype=release \
            -Dmodules=disabled \
            -Dintrospection=disabled \
            -Dcplusplus=false \
            -Dexamples=false \
            -Ddeprecated=false \
            -Djpeg=enabled \
            -Dwebp=enabled \
            -Dtiff=disabled \
            -Dopenjpeg=disabled \
            -Dspng=auto \
            -Dheif=auto \
            -Djpeg-xl=auto \
            -Dlcms=auto \
            -Dexif=auto \
            -Dcgif=auto \
            -Dimagequant=auto \
            -Dhighway=auto \
            -Dmagick=auto \
            -Dmagick-package=MagickCore
        meson compile -C build
        meson install -C build
    )
    rm -rf "$LIBVIPS_SRC"
    ldconfig
fi
vips --version

# PHP FFI (required by libvips binding)
PHP_VERSION=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
printf "; priority=99\nffi.enable = true\n" | tee /etc/php/${PHP_VERSION}/mods-available/vips.ini >/dev/null
phpenmod -v ${PHP_VERSION} vips

# composer
if ! command -v composer &>/dev/null; then
    echo "Installing composer"
    COMPOSER_CHECKSUM_VERIFY="$(php -r 'copy("https://composer.github.io/installer.sig", "php://stdout");')"
    php -r "copy('https://getcomposer.org/installer', 'composer-setup.php');"
    COMPOSER_HASH_FILE="$(php -r "echo hash_file('sha384', 'composer-setup.php');")"
    if [ "$COMPOSER_CHECKSUM_VERIFY" != "$COMPOSER_HASH_FILE" ]; then
        echo >&2 'ERROR: Invalid Composer installer checksum'
        rm composer-setup.php
        exit 1
    fi
    php composer-setup.php --install-dir=/usr/local/bin --filename=composer
    rm composer-setup.php
    chmod +x /usr/local/bin/composer
else
    composer selfupdate
fi

# safe update
update

systemctl restart apache2
systemctl enable --now redis-server
echo "[OK] Stack ready for Chevereto!"
