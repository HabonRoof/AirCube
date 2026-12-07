#!/bin/bash
# Compile or flash the PMS9103 firmware with ESPHome 2024.12.0.
# Pin defaults match the spare nixie-clock J3 adapter. Override any GPIO:
#   PMS_TX=GPIO36 PMS_RX=GPIO37 ROOM=lab ./build.sh compile

set -euo pipefail

cd "$(dirname "$0")"

CONFIG=pms9103.yaml

ROOM=${ROOM:-portable}
IP=${IP:-pms9103-${ROOM}.local}
PMS_TX=${PMS_TX:-GPIO4}
PMS_RX=${PMS_RX:-GPIO7}
BOOST_5V=${BOOST_5V:-GPIO35}

gpio_name() {
    local pin="$1"
    pin="${pin#GPIO}"
    pin="${pin#gpio}"
    echo "GPIO${pin}"
}

PMS_TX=$(gpio_name "$PMS_TX")
PMS_RX=$(gpio_name "$PMS_RX")
BOOST_5V=$(gpio_name "$BOOST_5V")

echo "========================================"
echo "Room:     $ROOM"
echo "Address:  $IP"
echo "PMS TX:   $PMS_TX  (ESP -> sensor RXD)"
echo "PMS RX:   $PMS_RX  (ESP <- sensor TXD)"
echo "5V EN:    $BOOST_5V"
echo "========================================"

cat > custom.yaml <<- EOF
substitutions:
  room_name: '$ROOM'
  wifi_ip: '$IP'
  pms_tx_pin: '$PMS_TX'
  pms_rx_pin: '$PMS_RX'
  boost_5v_pin: '$BOOST_5V'
EOF

ACTION=${1:-compile}
if [ "$ACTION" = "build" ]; then
    ACTION=compile
fi

if [ "$ACTION" = "upload" ] && [ "${OTA:-}" = "true" ]; then
    esphome upload "$CONFIG" --device "$IP"
else
    esphome "$ACTION" "$CONFIG"
fi
