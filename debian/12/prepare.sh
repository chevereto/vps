#!/usr/bin/env bash

set -e

if [ "$(id -u)" -ne 0 ]; then
    if ! command -v sudo &>/dev/null; then
        echo "sudo package is not installed. Please install sudo first."
        exit 1
    fi
    echo "Running with sudo privileges..."
    SUDO='sudo'
else
    SUDO=''
fi

cat <<EOF
Updating system packages...
This could take some minutes
EOF

install_php_repo() {
    if ! command -v curl &>/dev/null; then
        echo "curl is not installed. Installing curl..."
        $SUDO apt-get update -qq && $SUDO apt-get install -qq -y curl
    fi
    if ! command -v lsb_release &>/dev/null; then
        echo "installing lsb_release"
        $SUDO apt-get update -qq && $SUDO apt-get install -qq -y lsb-release
    fi
    $SUDO curl -sSLo /usr/share/keyrings/deb.sury.org-php.gpg https://packages.sury.org/php/apt.gpg
    $SUDO sh -c 'echo "deb [signed-by=/usr/share/keyrings/deb.sury.org-php.gpg] https://packages.sury.org/php/ $(lsb_release -sc) main" > /etc/apt/sources.list.d/php.list'
}

if ! dpkg -l | grep -q apt-transport-https; then
    echo "apt-transport-https is not installed"
    $SUDO apt-get update -qq && $SUDO apt-get install -qq -y apt-transport-https
    install_php_repo
else
    echo "apt-transport-https is already installed"
    install_php_repo
fi

update() {
    DEBIAN_FRONTEND=noninteractive $SUDO apt-get update -y -qq >/dev/null
    $SUDO apt-get upgrade -qq -y >/dev/null
}

update
read -p "Do you want to install nginx or apache? (nginx/apache): " webserver_choice
if [ "$webserver_choice" = "apache" ]; then
    $SUDO apt-get install -qq -y apache2 libapache2-mod-php8.3 certbot python3-certbot-apache
else
    $SUDO apt-get install -qq -y nginx-full php8.3-fpm certbot python3-certbot-nginx
fi

$SUDO apt-get install -qq -y ca-certificates software-properties-common unzip ffmpeg cron libimage-exiftool-perl exiftran
$SUDO apt-get install -qq -y mariadb-server
$SUDO apt-get install -qq -y redis-server
$SUDO apt-get install -qq -y php8.3 php8.3-{bcmath,common,cli,curl,fileinfo,gd,imagick,intl,mbstring,mysql,opcache,pdo,pdo-mysql,xml,xmlrpc,zip,redis}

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
    $SUDO apt-get install -qq -y $LIBVIPS_DEPS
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
        $SUDO meson install -C build
    )
    rm -rf "$LIBVIPS_SRC"
    $SUDO ldconfig
fi
vips --version

# PHP FFI (required by libvips binding)
PHP_VERSION=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
printf "; priority=99\nffi.enable = true\n" | $SUDO tee /etc/php/${PHP_VERSION}/mods-available/vips.ini >/dev/null
$SUDO phpenmod -v ${PHP_VERSION} vips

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
    $SUDO chmod +x /usr/local/bin/composer
else
    composer selfupdate
fi

# safe update
update

for svc in apache2 php${PHP_VERSION}-fpm; do
    if $SUDO systemctl is-enabled --quiet "$svc" 2>/dev/null; then
        $SUDO systemctl restart "$svc"
    fi
done
$SUDO systemctl enable --now redis-server
echo "[OK] Stack ready for Chevereto!"
