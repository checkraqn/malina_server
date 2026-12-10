#!/usr/bin/env sh
set -eu

BOOT_CONF="${1:-/boot/server.conf}"

if [ -f "./scripts/load-boot-config.sh" ]; then
  . ./scripts/load-boot-config.sh "$BOOT_CONF"
elif [ -f "$BOOT_CONF" ]; then
  set -a
  . "$BOOT_CONF"
  set +a
fi

MODE="${NET_MODE:-dhcp}"
IFACE="${NET_IFACE:-wlan0}"
APPLY="${APPLY_NETWORK:-0}"

echo "Network setup: mode=$MODE iface=$IFACE apply=$APPLY"

case "$MODE" in
  dhcp)
    echo "Configured $IFACE for DHCP client mode."
    if [ "$APPLY" = "1" ]; then
      ip link set "$IFACE" up || true
      if command -v dhclient >/dev/null 2>&1; then
        dhclient -nw "$IFACE" || true
      elif command -v udhcpc >/dev/null 2>&1; then
        udhcpc -i "$IFACE" -b || true
      fi
    fi
    ;;
  static)
    IP_ADDR="${STATIC_IP:-192.168.1.200}"
    NETMASK="${STATIC_NETMASK:-255.255.255.0}"
    GATEWAY="${STATIC_GATEWAY:-192.168.1.1}"
    DNS_ADDR="${STATIC_DNS:-1.1.1.1}"
    echo "Configured $IFACE for static IP: $IP_ADDR / $NETMASK (gw $GATEWAY, dns $DNS_ADDR)"
    if [ "$APPLY" = "1" ]; then
      ip addr flush dev "$IFACE" || true
      ip addr add "$IP_ADDR/$NETMASK" dev "$IFACE" || true
      ip link set "$IFACE" up || true
      ip route replace default via "$GATEWAY" dev "$IFACE" || true
      printf "nameserver %s\n" "$DNS_ADDR" > /etc/resolv.conf || true
    fi
    ;;
  dhcp-server)
    IP_ADDR="${STATIC_IP:-192.168.50.1}"
    NETMASK="${STATIC_NETMASK:-255.255.255.0}"
    START_IP="${DHCP_START:-192.168.50.10}"
    END_IP="${DHCP_END:-192.168.50.100}"
    echo "Configured $IFACE as local DHCP server: $IP_ADDR ($START_IP - $END_IP)"
    if [ "$APPLY" = "1" ]; then
      ip addr flush dev "$IFACE" || true
      ip addr add "$IP_ADDR/$NETMASK" dev "$IFACE" || true
      ip link set "$IFACE" up || true
      if command -v dnsmasq >/dev/null 2>&1; then
        pkill dnsmasq 2>/dev/null || true
        dnsmasq --interface="$IFACE" --bind-interfaces \
          --dhcp-range="$START_IP,$END_IP,12h" \
          --dhcp-option=option:router,"$IP_ADDR" || true
      fi
    fi
    ;;
  *)
    echo "Unsupported NET_MODE: $MODE (use dhcp, static, or dhcp-server)"
    exit 1
    ;;
esac
