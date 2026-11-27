#!/bin/sh

# Edit config:
# 1. Set MTU manually in awg config menu, value from config is not taken into account

g_vpn_server_ip='--SERVER_VPN_IP--'
g_server_physical_ipv4='--PHYSICAL_IPV4--'
g_mtu=--DESKTOP_MTU--
g_local_network='192.168.1.0/24'

g_root="$(cd "$(dirname "$0")" && pwd)"


##### without this - fail when 'wget' or 'apk update'
uci -q delete dhcp.@dnsmasq[0].server
uci add_list dhcp.@dnsmasq[0].server='1.1.1.1'
uci set dhcp.@dnsmasq[0].noresolv='1'
/etc/init.d/dnsmasq restart
##### install full wget, stub can not download from github
apk update
apk add wget-ssl

if ! $(wget -O - "https://raw.githubusercontent.com/Slava-Shchipunov/awg-openwrt/refs/heads/master/amneziawg-install.sh" \
		> "${g_root}/amneziawg-install.sh"); then
	echo 'Error while loading the script, exit'
	exit 1
fi
chmod u+x amneziawg-install.sh
if ! "${g_root}/amneziawg-install.sh" -en; then
	echo 'amneziawg-install.sh error, exit'
	exit 1
fi

##### disabling IPv6
uci set 'network.lan.ipv6=0'
uci set 'network.wan.ipv6=0'
uci set network.lan.delegate="0"
uci set 'dhcp.lan.dhcpv6=disabled'
uci -q delete dhcp.lan.dhcpv6
uci -q delete dhcp.lan.ra
uci -q delete network.globals.ula_prefix
uci -q delete network.wan6
/etc/init.d/odhcpd disable
/etc/init.d/odhcpd stop

##### dhcp settings
uci -q delete dhcp.@dnsmasq[0].server
uci add_list dhcp.@dnsmasq[0].server=${g_vpn_server_ip%/*}
uci set dhcp.@dnsmasq[0].noresolv='1'
uci add_list dhcp.lan.dhcp_option="26,${g_mtu}"
# vpn server already filter ipv6
uci set dhcp.@dnsmasq[0].filter_aaaa='0'

##### NTP servers
uci -q delete system.ntp.server
uci add_list system.ntp.server='216.239.35.4'
uci add_list system.ntp.server='129.6.15.25'
uci add_list system.ntp.server='162.159.200.1'

uci commit

sysctl -w net.ipv6.conf.all.disable_ipv6=1
echo 1 > /proc/sys/net/ipv6/conf/all/disable_ipv6
sysctl -w net.ipv6.conf.default.disable_ipv6=1
sysctl -w net.ipv6.conf.lo.disable_ipv6=1

g_target_file="/etc/config/firewall"
cat << EOF >> "${g_target_file}"
config zone
	option name 'awg'
	option input 'ACCEPT'
	option output 'ACCEPT'
	option forward 'ACCEPT'
	list network 'awg_iface'
	option masq '1'

config forwarding
    option src 'lan'
    option dest 'awg'

config ipset
	option name 'ru_ipv4_list'
	option family 'ipv4'
	option match 'dest_net'
	option loadfile '/root/ip_lists/ru_ipv4_list'

config ipset
	option name 'always_wan_list'
	option family 'ipv4'
	option match 'src_ip'
	option loadfile '/root/ip_lists/always_wan_local_hosts'

config rule
	option name 'Mark_traffic_for_AWG'
	option src 'lan'
	option dest '*'
	option proto 'all'
	option ipset '!ru_ipv4_list dest'
	option set_mark '0x1/0x1'
	option target 'MARK'

config rule
	option name 'Unmark_always_WAN'
	option src 'lan'
	option dest '*'
	option proto 'all'
	option ipset 'always_wan_list src'
	option set_mark '0x0/0x1'
	option target 'MARK'
EOF

g_target_file="/etc/config/network"
cat << EOF >> "${g_target_file}"
config interface 'awg_iface'
	option proto 'amneziawg'
	option mtu '${g_mtu}'
	option defaultroute '0'

config route
	option interface 'awg_iface'
	option target '0.0.0.0/0'
	option table '100'

config rule 'server_route'
	option dest '${g_server_physical_ipv4%/*}/32'
	option lookup 'main'
	option priority '99'
	option disabled 0

config rule
	option mark '0x1/0x1'
	option lookup '100'
	option priority '100'

config rule 'default_to_wan'
	option in 'lan'
	option lookup 'main'
	option priority '101'
EOF

g_target_file="/root/ip_lists/always_wan_local_hosts"
mkdir -p "$(dirname "${g_target_file}")"
cp "${g_root}/always_wan_local_hosts" "${g_target_file}"

g_target_file="/root/ip_lists/ru_ipv4_list"
mkdir -p "$(dirname "${g_target_file}")"
cp "${g_root}/ru_ipv4_list" "${g_target_file}"
echo "${g_local_network}" >> "${g_target_file}"

g_target_file="/usr/bin/raf_routing_mode"
cp "${g_root}/raf_routing_mode" "${g_target_file}"
chmod u+x "${g_target_file}"
