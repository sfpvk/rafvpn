PREFIX        ?= /usr/local
EXEC_PREFIX   ?= $(PREFIX)
BINDIR        ?= $(EXEC_PREFIX)/bin
LOCALSTATEDIR ?= $(PREFIX)/var
LIBDIR        ?= $(EXEC_PREFIX)/lib
SYSCONFDIR    ?= /etc
DESTDIR       ?=
SHELL         := /bin/bash

PROJECT_NAME := rafvpn
PHYSICAL_IFACE_NAME ?= eth0
SERVER_PORT ?= 4443
VPN_IFACE_NAME ?= awg31_0
NETWORK ?= 192.168.10.0/24
IS_ROUTER_NET ?= 0
# not implemented
BANDWIDTH ?= 0
WSTUNNEL_PATH ?= /usr/local/bin/wstunnel
RESERVE_SSH_SECRET_PATH ?= enter_your_path
RESERVE_SSH_PORT ?= 443

MTU := 1415
PHONE_MTU := 1270


PROJECT_DIR = $(LOCALSTATEDIR)/$(PROJECT_NAME)/$(VPN_IFACE_NAME)


.PHONY: all install uninstall clean

all:
	./scripts/compile '$(PHYSICAL_IFACE_NAME)' '$(SERVER_PORT)' '$(VPN_IFACE_NAME)' \
		'$(NETWORK)' '$(IS_ROUTER_NET)' '$(BANDWIDTH)' '$(MTU)' \
		'$(PHONE_MTU)' '$(PROJECT_NAME)' '$(LOCALSTATEDIR)' '$(WSTUNNEL_PATH)' \
		'$(RESERVE_SSH_SECRET_PATH)' '$(RESERVE_SSH_PORT)'

install: all
	install -d $(DESTDIR)$(BINDIR)
	install -d $(DESTDIR)$(LIBDIR)/systemd/system
	install -d $(DESTDIR)$(PROJECT_DIR)
	install -m 700 build/awgctl_$(VPN_IFACE_NAME) $(DESTDIR)$(BINDIR)
	install -m 600 build/{client_conf.tmpl,iface.conf} $(DESTDIR)$(PROJECT_DIR)
	install -m 700 build/start_iface $(DESTDIR)$(PROJECT_DIR)
	install -m 600 scripts/function_library $(DESTDIR)$(PROJECT_DIR)
	install -m 600 build/$(PROJECT_NAME)_$(VPN_IFACE_NAME).service $(DESTDIR)$(LIBDIR)/systemd/system
	./scripts/dnsmasq_installer install '$(VPN_IFACE_NAME)' '$(PROJECT_NAME).dnsmasq' '$(DESTDIR)$(SYSCONFDIR)/dnsmasq.d'
	paste -sd ',' src/AllowedIPs > $(DESTDIR)$(PROJECT_DIR)/AllowedIPs
	systemctl daemon-reload
	systemctl enable $(PROJECT_NAME)_$(VPN_IFACE_NAME).service
	@echo "Files from build/reserve_ssh must be installed manually"
	@echo "Router script is in build/router_sript"
	@echo "Linux script is in build/linux_sript"
	@echo "Reboot the system"

uninstall:
	-systemctl is-enabled $(PROJECT_NAME)_$(VPN_IFACE_NAME).service \
		&& systemctl disable $(PROJECT_NAME)_$(VPN_IFACE_NAME).service
	rm -f $(DESTDIR)$(BINDIR)/awgctl_$(VPN_IFACE_NAME)
	rm -rf $(DESTDIR)$(PROJECT_DIR)
	rm -f $(DESTDIR)$(LIBDIR)/systemd/system/$(PROJECT_NAME)_$(VPN_IFACE_NAME).service
	./scripts/dnsmasq_installer uninstall '$(VPN_IFACE_NAME)' '$(PROJECT_NAME).dnsmasq' '$(DESTDIR)$(SYSCONFDIR)/dnsmasq.d'
	@echo "Reserve ssh must be uninstalled manually"
	@echo "Reboot the system"

clean:
	rm -rf build
	rm -rf iplist/.xmake
	rm -rf iplist/.cache
	rm -rf iplist/build
	rm -rf iplist/compile_commands.json
	rm -rf iplist/ru_list/build
