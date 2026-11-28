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
UNCONDITIONAL_FORWARD_PREFIX ?= 28
# not implemented
BANDWIDTH ?= 0
MTU ?= 1415
PHONE_MTU ?= 1270
WSTUNNEL_PATH ?= /usr/local/bin/wstunnel
RESERVE_SSH_SECRET_PATH ?= 
RESERVE_SSH_PORT ?= 443


PROJECT_DIR = $(LOCALSTATEDIR)/$(PROJECT_NAME)/$(VPN_IFACE_NAME)


.PHONY: all install uninstall clean

all:
	@./scripts/compile '$(PHYSICAL_IFACE_NAME)' '$(SERVER_PORT)' '$(VPN_IFACE_NAME)' \
		'$(NETWORK)' '$(UNCONDITIONAL_FORWARD_PREFIX)' '$(BANDWIDTH)' '$(MTU)' \
		'$(PHONE_MTU)' '$(PROJECT_NAME)' '$(LOCALSTATEDIR)' '$(WSTUNNEL_PATH)' \
		'$(RESERVE_SSH_SECRET_PATH)' '$(RESERVE_SSH_PORT)'

install: all
	install -d $(DESTDIR)$(BINDIR)
	install -d $(DESTDIR)$(SYSCONFDIR)/dnsmasq.d
	install -d $(DESTDIR)$(LIBDIR)/systemd/system
	install -d $(DESTDIR)$(PROJECT_DIR)
	install -m 700 build/awgctl_$(VPN_IFACE_NAME) $(DESTDIR)$(BINDIR)
	install -m 744 build/$(PROJECT_NAME)_$(VPN_IFACE_NAME).dnsmasq $(DESTDIR)$(SYSCONFDIR)/dnsmasq.d
	install -m 600 build/{client_conf.tmpl,iface.conf} $(DESTDIR)$(PROJECT_DIR)
	install -m 700 build/start_iface $(DESTDIR)$(PROJECT_DIR)
	install -m 600 src/AllowedIPs $(DESTDIR)$(PROJECT_DIR)
	install -m 600 scripts/function_library $(DESTDIR)$(PROJECT_DIR)
	install -m 600 build/$(PROJECT_NAME)_$(VPN_IFACE_NAME).service $(DESTDIR)$(LIBDIR)/systemd/system
	systemctl daemon-reload
	systemctl enable $(PROJECT_NAME)_$(VPN_IFACE_NAME).service
	@echo "Files from build/reserve_ssh must be installed manually"
	@echo "Router script is in build/router_sript"
	@echo "If needed, move /usr/local/etc/dnsmasq.d/* to /etc/dnsmasq.d/*"
	@echo "Reboot the system"

uninstall:
	-systemctl is-enabled $(PROJECT_NAME)_$(VPN_IFACE_NAME).service \
		&& systemctl disable $(PROJECT_NAME)_$(VPN_IFACE_NAME).service
	rm -f $(DESTDIR)$(BINDIR)/awgctl_$(VPN_IFACE_NAME)
	rm -f $(DESTDIR)$(SYSCONFDIR)/dnsmasq.d/$(PROJECT_NAME)_$(VPN_IFACE_NAME).dnsmasq
	rm -rf $(DESTDIR)$(PROJECT_DIR)
	rm -f $(DESTDIR)$(LIBDIR)/systemd/system/$(PROJECT_NAME)_$(VPN_IFACE_NAME).service
	@echo "Reserve ssh must be uninstalled manually"
	@echo "If needed, remove /etc/dnsmasq.d/*.dnsmasq"
	@echo "Reboot the system"

clean:
	rm -rf build
