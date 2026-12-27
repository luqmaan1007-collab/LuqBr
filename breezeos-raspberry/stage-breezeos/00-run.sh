#!/bin/bash
set -e
install -d "${ROOTFS_DIR}/usr/share/breezeos" "${ROOTFS_DIR}/etc/sddm.conf.d" "${ROOTFS_DIR}/usr/local/sbin"
cp -a files/. "${ROOTFS_DIR}/"
install -m 0755 "${ROOTFS_DIR}/usr/local/bin/breeze-shell" "${ROOTFS_DIR}/usr/local/bin/breeze-shell"
install -m 0755 "${ROOTFS_DIR}/usr/local/bin/breeze-open" "${ROOTFS_DIR}/usr/local/bin/breeze-open"
install -m 0755 "${ROOTFS_DIR}/usr/local/sbin/breeze-useradd" "${ROOTFS_DIR}/usr/local/sbin/breeze-useradd"
on_chroot << EOF
systemctl enable sddm
systemctl disable lightdm 2>/dev/null || true
EOF
