#!/usr/bin/env bash
set -euo pipefail

zone="${FIREWALL_ZONE:-FedoraServer}"
lan_cidr="${LAN_CIDR:-192.168.1.0/24}"
ports=(32400 8989 7878 9696 8686 6500 5055 7474 3000 8181 8090 9898 8095)
udp_ports=(32410 32412 32413 32414)

for port in "${ports[@]}"; do
  rule="rule family=\"ipv4\" source address=\"$lan_cidr\" port port=\"$port\" protocol=\"tcp\" accept"
  if ! sudo firewall-cmd --permanent --zone="$zone" --query-rich-rule="$rule" >/dev/null; then
    sudo firewall-cmd --permanent --zone="$zone" --add-rich-rule="$rule"
  fi
done

for port in "${udp_ports[@]}"; do
  rule="rule family=\"ipv4\" source address=\"$lan_cidr\" port port=\"$port\" protocol=\"udp\" accept"
  if ! sudo firewall-cmd --permanent --zone="$zone" --query-rich-rule="$rule" >/dev/null; then
    sudo firewall-cmd --permanent --zone="$zone" --add-rich-rule="$rule"
  fi
done

sudo firewall-cmd --reload
printf 'Allowed TCP ports %s and UDP ports %s from %s in zone %s.\n' "${ports[*]}" "${udp_ports[*]}" "$lan_cidr" "$zone"
