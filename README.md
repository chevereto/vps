# Chevereto VPS

> 🔔 [Subscribe](https://chevereto.com/go/newsletter) to don't miss any update regarding Chevereto.

<img alt="Chevereto" src="LOGO.svg" width="100%">

[![Docs](https://img.shields.io/badge/docs-50C878?style=flat-square)](https://docs.chevereto.com/)
[![Blog](https://img.shields.io/badge/blog-coral?style=flat-square)](https://blog.chevereto.com/)
[![Community](https://img.shields.io/badge/community-dodgerblue?style=flat-square)](https://chevereto.com/community)
[![Demo](https://img.shields.io/badge/demo-hotpink?style=flat-square)](https://demo.chevereto.com)
[![Editions](https://img.shields.io/badge/editions-goldenrod?style=flat-square)](https://docs.chevereto.com/introduction/editions/compare.html)
[![Chevereto Cloud](https://img.shields.io/badge/cloud-deepskyblue?style=flat-square)](https://cloud.chevereto.com)
[![Youtube](https://img.shields.io/badge/YouTube-red?style=flat-square)](https://www.youtube.com/@cheveretocms)
[![Awesome F/OSS](https://img.shields.io/badge/Awesome_F%2FOSS-Certified-black?colorA=&colorB=874efe&style=flat-square)](https://awsmfoss.com/chevereto/)

Collection of bash scripts to install Chevereto in any VPS (Virtual Private Server).

## Stack

* PHP
* Apache HTTP Web server
* MySQL Server
* Redis
* libvips (built from source, see below)
* Composer
* FFmpeg
* Certbot
* ExifTool
* exiftran

## libvips

The `prepare.sh` scripts build [libvips](https://github.com/libvips/libvips) from source at `/usr/local` (same version and build options as [chevereto/docker](https://github.com/chevereto/docker)), enable PHP FFI (`ffi.enable = true`) and `new.sh` sets `CHEVERETO_IMAGE_LIBRARY` to `vips`.

Optional formats (HEIF/AVIF, JPEG XL, GIF save via cgif, SPNG, Highway SIMD, ImageMagick fallback) are enabled when the distro provides the required libraries, so older systems get fewer formats. Run `vips --vips-config` to check what got enabled.

## Instructions

* Root login to your VPS
* Run the following script(s)

## Ubuntu

> **Note**: Ubuntu LTS 26.04 is recommended. If you run other system you may need to alter the scripts. Feel free to contribute.

### Prepare Ubuntu

The [prepare.sh](ubuntu/26.04/prepare.sh) script install the system stack on Ubuntu.

Reboot the VPS to make sure to apply any pending kernel updates:

```sh
systemctl reboot
```

Make sure to change `26.04` to match your Ubuntu LTS:

```sh
bash <(curl -s https://raw.githubusercontent.com/chevereto/vps/4.5/ubuntu/26.04/prepare.sh)
```

> Available 20.04, 22.04, 24.04 and 26.04

This message will be shown on success:

```plain
[OK] Stack ready for Chevereto!
```

## Debian

> **Note**: Debian 12 is recommended.
> **Note**: Debian uses MariaDB.

### Prepare Debian

The [prepare.sh](debian/12/prepare.sh) script install the system stack on Debian.

Reboot the VPS to make sure to apply any pending kernel updates:

```sh
systemctl reboot
```

Make sure to change `12` to match your Debian (available 12).

```sh
bash <(curl -s https://raw.githubusercontent.com/chevereto/vps/4.5/debian/12/prepare.sh)
```

This message will be shown on success:

```plain
[OK] Stack ready for Chevereto!
```

## Common

* The scripts at `common/` will work under any unix-like system
* Requires `curl` and `unzip`

### New

The [new.sh](common/new.sh) script downloads Chevereto and configures Apache HTTP Web server, MySQL, Redis and CRON. Its purpose is to prepare for [Chevereto Installation](https://v4-docs.chevereto.com/application/installing/installation.html).

This is intended to brand new installations and it should run after prepare step as it assumes that the system stack is ready.

```sh
bash <(curl -s https://raw.githubusercontent.com/chevereto/vps/4.5/common/new.sh)
```

#### Notes

On the server:

* The web root is located at `/var/www/html`
* The MySQL root password is saved at `/root/.mysql_password`
* The Redis password is saved at `/root/.redis_password` (Redis listens on localhost only)
* Logs are at `/var/log/apache2`

IMPORTANT:

* Secure your database by running `mysql_secure_installation`

### Get

The [get.sh](common/get.sh) script download and extracts Chevereto in the **current working folder**.

* `cd` into the website project folder (for example `/var/www/html`)
* Run the following command

```sh
bash <(curl -s https://raw.githubusercontent.com/chevereto/vps/4.5/common/get.sh)
```

### Cloudflare remote IP

The [cf-remoteip.sh](common/cf-remoteip.sh) script syncs the known IPs for CloudFlare remote IP. This **must** be used if you are using CloudFlare.

> **Warning**: If you use CloudFlare and not complete this setup your Chevereto installation won't be able to retrieve real visitors IP.

```sh
bash <(curl -s https://raw.githubusercontent.com/chevereto/vps/4.5/common/cf-remoteip.sh)
```

* To save the above script in your VPS:

```sh
curl -f -SOJL \
    --output-dir /etc/apache2 \
    https://raw.githubusercontent.com/chevereto/vps/4.5/common/cf-remoteip.sh
```

* To add the above script to CRON (cron.d) to keep these IP ranges auto updated:

```sh
cat >/etc/cron.d/cf-remoteip <<EOM
30 3 * * * /etc/apache2/cf-remoteip.sh >/dev/null 2>&1
EOM
```

### HTTPS setup

Run the following command to get automatic renewable HTTPS thanks to certbot. Mind to change `example.com` with the target domain(s).

```sh
certbot --apache -d example.com
```

If you are using `www.` subdomain you can add it like this:

```sh
certbot --apache -d example.com -d www.example.com
```

### Wipe leftovers

The [wipe-v3-leftovers.sh](common/wipe-v3-leftovers.sh) script removes any previous Chevereto V3 installation leftovers from the current working folder.

```sh
bash <(curl -s https://raw.githubusercontent.com/chevereto/vps/4.5/common/wipe-v3-leftovers.sh)
```
