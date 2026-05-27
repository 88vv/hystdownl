#!/usr/bin/env bash
set -Eeuo pipefail

CADDY_CONTAINER="${CADDY_CONTAINER:-caddy-selfsteal}"
REMNA_DIR="${REMNA_DIR:-/opt/remnanode}"
XRAY_VERSION="${XRAY_VERSION:-v26.5.9}"
PANEL_CONFIG_PATH="${PANEL_CONFIG_PATH:-$REMNA_DIR/config.json}"

YOUTUBE_PUBLIC_KEY="${YOUTUBE_PUBLIC_KEY:-x66oO2590JK3ISiVyJUPRR-z9LqSJ7H2-9RF3ogzkkU}"

say() {
  echo
  echo "=== $* ==="
}

ask_yes_no() {
  local prompt="$1"
  local answer

  while true; do
    read -r -p "$prompt [да/нет]: " answer
    case "${answer,,}" in
      да|д|yes|y) return 0 ;;
      нет|н|no|n) return 1 ;;
      *) echo "Ответь: да или нет" ;;
    esac
  done
}

need_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    echo "Ошибка: запусти скрипт от root."
    exit 1
  fi
}

need_root

say "Ввод данных"

read -r -p "Введите домен ноды, например usa.alpinainfra.net: " DOMAIN
DOMAIN="${DOMAIN// /}"

if [[ -z "$DOMAIN" ]]; then
  echo "Ошибка: домен не может быть пустым."
  exit 1
fi

USE_YOUTUBE="no"
YOUTUBE_UUID=""
YOUTUBE_DOMAIN=""

if ask_yes_no "Включить YouTube outbound через bridge?"; then
  USE_YOUTUBE="yes"

  read -r -p "Введите UUID bridge-пользователя: " YOUTUBE_UUID
  YOUTUBE_UUID="${YOUTUBE_UUID// /}"

  read -r -p "Введите домен YouTube bridge, например yt.example.com: " YOUTUBE_DOMAIN
  YOUTUBE_DOMAIN="${YOUTUBE_DOMAIN// /}"

  if [[ -z "$YOUTUBE_UUID" || -z "$YOUTUBE_DOMAIN" ]]; then
    echo "Ошибка: UUID и домен YouTube bridge не могут быть пустыми."
    exit 1
  fi
fi

say "Проверяем Docker первым делом"

if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1; then
  echo "Docker или docker compose не найден."

  if ask_yes_no "Запустить установщик RemnaNode, который поставит docker compose и ноду?"; then
    bash <(curl -fsSL https://raw.githubusercontent.com/88vv/autoremnanodeinstaller/main/i/i.sh)
  else
    echo "Остановка: без Docker / docker compose продолжать нельзя."
    exit 1
  fi
fi

if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1; then
  echo "Ошибка: Docker / docker compose всё ещё не найден после установщика."
  exit 1
fi

say "Docker найден"
docker --version
docker compose version

say "Генерируем готовый конфиг для панели"

mkdir -p "$REMNA_DIR"

if [[ "$USE_YOUTUBE" == "yes" ]]; then
  cat > "$PANEL_CONFIG_PATH" <<EOF
{
  "log": {
    "error": "/var/log/remnanode/error.log",
    "access": "/var/log/remnanode/access.log",
    "loglevel": "error"
  },
  "inbounds": [
    {
      "tag": "${DOMAIN}-hysteria",
      "port": 443,
      "listen": "0.0.0.0",
      "protocol": "hysteria",
      "settings": {
        "clients": [],
        "version": 2
      },
      "streamSettings": {
        "network": "hysteria",
        "security": "tls",
        "finalmask": {
          "quicParams": {
            "debug": false,
            "congestion": "bbr"
          }
        },
        "tlsSettings": {
          "alpn": [
            "h3"
          ],
          "certificates": [
            {
              "keyFile": "/etc/letsencrypt/live/${DOMAIN}/privkey.pem",
              "certificateFile": "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem"
            }
          ]
        },
        "hysteriaSettings": {
          "version": 2
        }
      }
    }
  ],
  "outbounds": [
    {
      "tag": "DIRECT",
      "protocol": "freedom"
    },
    {
      "tag": "youtube-service",
      "protocol": "vless",
      "settings": {
        "vnext": [
          {
            "port": 443,
            "users": [
              {
                "id": "${YOUTUBE_UUID}",
                "flow": "xtls-rprx-vision",
                "encryption": "none"
              }
            ],
            "address": "${YOUTUBE_DOMAIN}"
          }
        ]
      },
      "streamSettings": {
        "network": "raw",
        "security": "reality",
        "realitySettings": {
          "xver": 0,
          "shortId": "",
          "publicKey": "${YOUTUBE_PUBLIC_KEY}",
          "serverName": "${YOUTUBE_DOMAIN}",
          "fingerprint": "chrome"
        }
      }
    },
    {
      "tag": "BLOCK",
      "protocol": "blackhole"
    },
    {
      "tag": "TORRENT",
      "protocol": "blackhole"
    }
  ],
  "routing": {
    "rules": [
      {
        "ip": [
          "geoip:private"
        ],
        "type": "field",
        "outboundTag": "BLOCK"
      },
      {
        "type": "field",
        "domain": [
          "geosite:private"
        ],
        "outboundTag": "BLOCK"
      },
      {
        "type": "field",
        "protocol": [
          "bittorrent"
        ],
        "outboundTag": "TORRENT"
      },
      {
        "type": "field",
        "domain": [
          "domain:youtube.com",
          "domain:youtu.be",
          "domain:googlevideo.com",
          "domain:ytimg.com",
          "domain:ggpht.com",
          "domain:yt3.ggpht.com",
          "domain:youtubei.googleapis.com",
          "domain:youtube.googleapis.com",
          "domain:youtube-nocookie.com",
          "domain:mtalk.google.com",
          "domain:mtalk2.google.com",
          "domain:mtalk4.google.com",
          "domain:alt1-mtalk.google.com",
          "domain:alt2-mtalk.google.com",
          "domain:alt3-mtalk.google.com",
          "domain:alt4-mtalk.google.com",
          "domain:alt5-mtalk.google.com",
          "domain:alt6-mtalk.google.com",
          "domain:alt7-mtalk.google.com",
          "domain:alt8-mtalk.google.com",
          "domain:fcm.googleapis.com",
          "domain:fcm-xmpp.googleapis.com",
          "domain:push.apple.com",
          "domain:api.push.apple.com",
          "domain:push-apple.com.akadns.net",
          "domain:fonts.gstatic.com",
          "domain:fonts.googleapis.com",
          "domain:www.gstatic.com",
          "domain:static.doubleclick.net",
          "domain:pagead2.googlesyndication.com",
          "domain:ade.googlesyndication.com",
          "domain:ad.doubleclick.net",
          "domain:googleads.g.doubleclick.net",
          "domain:clients4.google.com",
          "domain:www.googleadservices.com",
          "domain:ogads-pa.clients6.google.com",
          "domain:tbank.ru",
          "domain:tinkoff.ru",
          "domain:business.tbank.ru",
          "domain:education.tbank.ru",
          "domain:t-j.ru",
          "domain:cdn-tinkoff.ru",
          "domain:sber.ru",
          "domain:sberbank.ru",
          "domain:sberbank.com",
          "domain:online.sberbank.ru",
          "domain:apps.sber.ru",
          "domain:apps.sberbank.ru",
          "domain:sbermobile.ru",
          "domain:vtb.ru",
          "domain:www.vtb.ru",
          "domain:online.vtb.ru",
          "domain:alfabank.ru",
          "domain:gosuslugi.ru",
          "domain:esia.gosuslugi.ru",
          "domain:nalog.gov.ru",
          "domain:mos.ru",
          "domain:yandex.ru",
          "domain:ya.ru",
          "domain:yandex.com",
          "domain:yandex.net",
          "domain:yastatic.net",
          "domain:yandex.cloud",
          "domain:yandexcloud.net",
          "domain:auto.ru",
          "domain:dzen.ru",
          "domain:market.yandex.ru",
          "domain:music.yandex.ru",
          "domain:browser.yandex.ru",
          "domain:maps.yandex.ru",
          "domain:go.yandex",
          "domain:eda.yandex.ru",
          "domain:vk.com",
          "domain:vk.me",
          "domain:vkvideo.ru",
          "domain:ok.ru",
          "domain:max.ru",
          "domain:mail.ru",
          "domain:inbox.ru",
          "domain:bk.ru",
          "domain:list.ru",
          "domain:internet.ru",
          "domain:xmail.ru",
          "domain:ozon.ru",
          "domain:finance.ozon.ru",
          "domain:wb.ru",
          "domain:wildberries.ru",
          "domain:id.wb.ru",
          "domain:megamarket.ru",
          "domain:avito.ru",
          "domain:2gis.ru",
          "domain:help.2gis.ru",
          "domain:business.2gis.ru",
          "domain:dev.2gis.ru",
          "domain:mts.ru",
          "domain:megafon.ru",
          "domain:beeline.ru",
          "domain:cabinet.beeline.ru",
          "domain:pro.beeline.ru",
          "domain:t2.ru",
          "domain:yota.ru",
          "domain:rutube.ru",
          "domain:kinopoisk.ru",
          "domain:rustore.ru",
          "domain:samokat.ru",
          "domain:nspk.ru",
          "domain:cdek.ru",
          "domain:global.cdek.ru",
          "domain:whale.io",
          "domain:stake.com",
          "domain:yoomoney.ru",
          "domain:yookassa.ru",
          "domain:alpinavpn.com"
        ],
        "outboundTag": "youtube-service"
      },
      {
        "type": "field",
        "network": "tcp,udp",
        "outboundTag": "DIRECT"
      }
    ],
    "domainStrategy": "AsIs"
  }
}
EOF
else
  cat > "$PANEL_CONFIG_PATH" <<EOF
{
  "log": {
    "error": "/var/log/remnanode/error.log",
    "access": "/var/log/remnanode/access.log",
    "loglevel": "error"
  },
  "inbounds": [
    {
      "tag": "${DOMAIN}-hysteria",
      "port": 443,
      "listen": "0.0.0.0",
      "protocol": "hysteria",
      "settings": {
        "clients": [],
        "version": 2
      },
      "streamSettings": {
        "network": "hysteria",
        "security": "tls",
        "finalmask": {
          "quicParams": {
            "debug": false,
            "congestion": "bbr"
          }
        },
        "tlsSettings": {
          "alpn": [
            "h3"
          ],
          "certificates": [
            {
              "keyFile": "/etc/letsencrypt/live/${DOMAIN}/privkey.pem",
              "certificateFile": "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem"
            }
          ]
        },
        "hysteriaSettings": {
          "version": 2
        }
      }
    }
  ],
  "outbounds": [
    {
      "tag": "DIRECT",
      "protocol": "freedom"
    },
    {
      "tag": "BLOCK",
      "protocol": "blackhole"
    }
  ],
  "routing": {
    "rules": [
      {
        "type": "field",
        "ip": [
          "geoip:private"
        ],
        "outboundTag": "BLOCK"
      },
      {
        "type": "field",
        "domain": [
          "geosite:private"
        ],
        "outboundTag": "BLOCK"
      },
      {
        "type": "field",
        "protocol": [
          "bittorrent"
        ],
        "outboundTag": "BLOCK"
      },
      {
        "type": "field",
        "network": "tcp,udp",
        "outboundTag": "DIRECT"
      }
    ],
    "domainStrategy": "AsIs"
  }
}
EOF
fi

echo
echo "==================== ГОТОВЫЙ КОНФИГ ДЛЯ ПАНЕЛИ ===================="
cat "$PANEL_CONFIG_PATH"
echo
echo "===================================================================="

say "Проверяем/устанавливаем Certbot"

if ! command -v certbot >/dev/null 2>&1; then
  echo "Certbot не найден, устанавливаем..."
  apt update
  apt install -y certbot curl openssl
else
  echo "Certbot уже установлен:"
  certbot --version
fi

say "Останавливаем Caddy, чтобы освободить порт 80"

docker stop "$CADDY_CONTAINER" 2>/dev/null || true

say "Чистим старый Certbot-сертификат, если был"

certbot delete --cert-name "$DOMAIN" --non-interactive 2>/dev/null || true

rm -rf "/etc/letsencrypt/live/$DOMAIN"
rm -rf "/etc/letsencrypt/archive/$DOMAIN"
rm -f "/etc/letsencrypt/renewal/$DOMAIN.conf"

say "Выпускаем новый сертификат"

certbot certonly \
  --standalone \
  --preferred-challenges http \
  --http-01-port 80 \
  -d "$DOMAIN" \
  --agree-tos \
  --register-unsafely-without-email \
  --non-interactive \
  --force-renewal

say "Проверяем сертификат"

ls -la "/etc/letsencrypt/live/$DOMAIN/" 2>/dev/null || {
  echo "Ошибка: папка сертификата не создана."
  exit 1
}

openssl x509 \
  -in "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" \
  -noout -dates -issuer -subject

say "Переходим в $REMNA_DIR"

cd "$REMNA_DIR" || {
  echo "Ошибка: папка $REMNA_DIR не найдена."
  exit 1
}

say "Скачиваем geoip.dat и geosite.dat"

curl -L https://github.com/v2fly/geoip/releases/latest/download/geoip.dat -o geoip.dat
curl -L https://github.com/v2fly/domain-list-community/releases/latest/download/dlc.dat -o geosite.dat

say "Делаем backup docker-compose.yml"

if [[ ! -f docker-compose.yml ]]; then
  echo "Ошибка: docker-compose.yml не найден в $REMNA_DIR"
  exit 1
fi

cp docker-compose.yml "docker-compose.yml.bak.$(date +%F_%H-%M-%S)"

say "Добавляем volumes в docker-compose.yml, если их нет"

if ! grep -q './geoip.dat:/usr/local/share/xray/geoip.dat' docker-compose.yml; then
  sed -i '/- "\/var\/log\/remnanode:\/var\/log\/remnanode"/a\      - "./geoip.dat:/usr/local/share/xray/geoip.dat"\n      - "./geosite.dat:/usr/local/share/xray/geosite.dat"' docker-compose.yml
fi

if ! grep -q '/etc/letsencrypt:/etc/letsencrypt:ro' docker-compose.yml; then
  sed -i '/- "\/var\/log\/remnanode:\/var\/log\/remnanode"/a\      - "/etc/letsencrypt:/etc/letsencrypt:ro"' docker-compose.yml
fi

say "Проверяем docker-compose.yml"

grep -n 'geoip.dat\|geosite.dat\|letsencrypt' docker-compose.yml || true

say "Перезапускаем remnanode"

docker compose down
docker compose up -d

say "Финальный этап: обновляем Xray / RemnaNode до $XRAY_VERSION"

printf "M\n%s\n" "$XRAY_VERSION" | bash <(curl -fsSL https://raw.githubusercontent.com/DigneZzZ/remnawave-scripts/main/remnanode-xray-update.sh)

say "Готово"

echo "Домен: $DOMAIN"
echo "Конфиг для панели сохранён здесь:"
echo "$PANEL_CONFIG_PATH"
echo
echo "Сертификаты:"
echo "/etc/letsencrypt/live/$DOMAIN/fullchain.pem"
echo "/etc/letsencrypt/live/$DOMAIN/privkey.pem"
echo
echo "Caddy оставлен остановленным."
