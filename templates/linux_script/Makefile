PREFIX        ?= /usr/local
EXEC_PREFIX   ?= $(PREFIX)
DATAROOTDIR   ?= $(PREFIX)/share
LIBDIR        ?= $(EXEC_PREFIX)/lib
SHELL         := /bin/bash

PROJECT_NAME := --PROJECT_NAME--
LOCAL_NETWORK := 192.168.1.0/24
SERVER_PHYSICAL_IPV4 := --SERVER_PHYSICAL_IPV4--
VPN_SERVER_IP := --VPN_SERVER_IP--


PROJECT_DIR = $(DATAROOTDIR)/$(PROJECT_NAME)


.PHONY: all install uninstall clean

all: clean
	mkdir build
	cp templates/* build
	sed -i "s/--PROJECT_NAME_SEC--/$(PROJECT_NAME)/" build/start_iface
	sed -i "s|--SERVER_VPN_IP--|$(VPN_SERVER_IP)|" build/start_iface
	sed -i "s|--PROJECT_DIR--|$(PROJECT_DIR)|" build/systemd.service
	printf "%s\n%s/32\n" "$(LOCAL_NETWORK)" "$(SERVER_PHYSICAL_IPV4)" >> build/ru_ipv4_list

install: all
	install -d $(DESTDIR)$(BINDIR)
	install -d $(DESTDIR)$(LIBDIR)/systemd/system
	install -d $(DESTDIR)$(PROJECT_DIR)
	install -m 700 build/start_iface $(DESTDIR)$(PROJECT_DIR)
	install -m 600 build/ru_ipv4_list $(DESTDIR)$(PROJECT_DIR)
	install -m 600 build/systemd.service $(DESTDIR)$(LIBDIR)/systemd/system/$(PROJECT_NAME).service
	systemctl daemon-reload
	systemctl enable $(PROJECT_NAME).service
	@echo "Place the iface config file into $(PROJECT_DIR)"
	@echo "Reboot the system"

uninstall:
	-systemctl is-enabled $(PROJECT_NAME).service \
		&& systemctl disable $(PROJECT_NAME).service
	rm -rf $(DESTDIR)$(PROJECT_DIR)
	rm -f $(DESTDIR)$(LIBDIR)/systemd/system/$(PROJECT_NAME).service
	@echo "Reboot the system"

clean:
	rm -rf build
