# Minimal system
AddPackage archlinux-keyring # Arch Linux PGP keyring
AddPackage base              # Minimal package set to define a basic Arch Linux installation
AddPackage sudo              # Give certain users the ability to run some commands as root
CreateFile /etc/ld.so.preload >/dev/null

# Localization
cat >"$(CreateFile /etc/locale.conf)" <<EOF
LANG=en_US.UTF-8
LANGUAGE=en_US.UTF-8
EOF

glibc_locale_gen="$(GetPackageOriginalFile glibc /etc/locale.gen)"
sed -i 's/^#\(en_US.UTF-8\)/\1/g' "$glibc_locale_gen"

CreateLink /etc/localtime /usr/share/zoneinfo/Europe/Berlin

# Package management
AddPackage base-devel             # Required for building AUR packages
AddPackage arch-audit             # A utility like pkg-audit based on Arch Security Team data
AddPackage --foreign aconfmgr-git # A configuration manager for Arch Linux
AddPackage namcap                 # A Pacman package analyzer
AddPackage pacman-contrib         # Contributed scripts and tools for pacman systems
AddPackage --foreign paru         # Feature packed AUR helper
AddPackage pkgfile                # a pacman .files metadata explorer
AddPackage rate-mirrors           # Everyday-use client-side map-aware mirror ranking tool

# Prune the package cache weekly, keeping the last two versions
sed -i 's/^PACCACHE_ARGS=.*/PACCACHE_ARGS=-k2/' "$(GetPackageOriginalFile pacman-contrib /etc/conf.d/pacman-contrib)"
CreateLink /etc/systemd/system/timers.target.wants/paccache.timer /usr/lib/systemd/system/paccache.timer

# Don't compress built packages
cat >"$(CreateFile /etc/makepkg.conf.d/uncompressed.conf)" <<-EOF
	PKGEXT='.pkg.tar'
	SRCEXT='.src.tar'
EOF

pacman_conf="$(GetPackageOriginalFile pacman /etc/pacman.conf)"
sed -i '/ParallelDownloads/{s/5/10/;}' "$pacman_conf"
sed -i '/\[multilib\]/{s/^#//; n; s/^#//;}' "$pacman_conf"

# GNOME 51 / mutter 51.1 crashes GDM on NVIDIA boxes (https://gitlab.gnome.org/GNOME/mutter/-/issues/5110).
# Partial upgrade, unsupported on Arch: drop this once mutter > 51.1 is in [extra].
if DetectNvidiaGPU; then
	gnome_pin='mutter gnome-shell gdm libgdm gjs gnome-session gnome-settings-daemon gsettings-desktop-schemas gsettings-system-schemas gnome-control-center gnome-keybindings gnome-desktop gnome-desktop-4 gnome-desktop-common xdg-desktop-portal-gnome nautilus libnautilus-extension gnome-keyring dconf'
	sed -i "s|^#IgnorePkg   =.*|IgnorePkg = ${gnome_pin}|" "$pacman_conf"
fi

CopyFile /etc/pacman.d/hooks/arch-audit.hook
CopyFile /etc/pacman.d/hooks/mirrorupgrade.hook


if DetectWSL; then

	# Set the default user in WSL
	CopyFile /etc/wsl.conf

else # Don't need a kernel or filesystems in WSL

	# Default kernel
	AddPackage linux         # The Linux kernel and modules
	AddPackage linux-headers # Headers and scripts for building modules for the Linux kernel

	# Backup kernel
	AddPackage linux-lts         # The LTS Linux kernel and modules
	AddPackage linux-lts-headers # Headers and scripts for building modules for the LTS Linux kernel

	# Boot
	AddPackage --foreign systemd-boot-pacman-hook # Pacman hook to upgrade systemd-boot after systemd upgrade.

	# EFI filesystem support
	AddPackage exfatprogs # exFAT filesystem userspace utilities for the Linux Kernel exfat driver

	# Main filesystem support
	AddPackage e2fsprogs # Ext2/3/4 filesystem utilities

	if ! DetectVM; then

		# Processor support
		DetectAMDCPU && AddPackage amd-ucode     # Microcode update image for AMD CPUs
		DetectIntelCPU && AddPackage intel-ucode # Microcode update files for Intel CPUs

		# Firmware (hardware-gated; do NOT add the linux-firmware metapackage)
		DetectAMDGPU         && AddPackage linux-firmware-amdgpu   # Firmware for AMD Radeon GPUs
		DetectAMDGPU         && AddPackage linux-firmware-radeon   # Firmware for legacy ATI/Radeon GPUs
		{ DetectIntelGPU || DetectIntelNetwork; } && \
			AddPackage linux-firmware-intel                          # Firmware for Intel GPUs / Wi-Fi / Bluetooth
		DetectNvidiaGPU      && AddPackage linux-firmware-nvidia   # Firmware for NVIDIA GPUs and SoCs
		DetectAtherosNetwork && AddPackage linux-firmware-atheros  # Firmware for Atheros / QCA wireless
		DetectBroadcomNetwork && AddPackage linux-firmware-broadcom # Firmware for Broadcom / Cypress network
		DetectMediaTekNetwork && AddPackage linux-firmware-mediatek # Firmware for MediaTek wireless
		DetectRealtek && AddPackage linux-firmware-realtek  # Firmware for Realtek devices
		DetectCirrusAudio    && AddPackage linux-firmware-cirrus   # Firmware for Cirrus Logic audio codecs
		DetectIntelAudio && AddPackage sof-firmware # Sound Open Firmware

		# Hardware support
		AddPackage fwupd                  # Simple daemon to allow session software to update firmware
		DetectNVMe && AddPackage nvme-cli # NVM-Express user space tooling for Linux
		DetectNVMe && CreateLink /etc/systemd/system/timers.target.wants/fstrim.timer /usr/lib/systemd/system/fstrim.timer
		AddPackage smartmontools          # Control and monitor S.M.A.R.T. enabled drives
		CreateLink /etc/systemd/system/multi-user.target.wants/smartd.service /usr/lib/systemd/system/smartd.service

		# Extra file system support... just in case
		AddPackage btrfs-progs    # Btrfs filesystem utilities
		AddPackage dosfstools     # DOS filesystem utilities
		AddPackage f2fs-tools     # Tools for Flash-Friendly File System (F2FS)
		AddPackage nilfs-utils    # A log-structured file system supporting continuous snapshotting (userspace utils)
		AddPackage ntfs-3g        # NTFS filesystem driver and utilities
		AddPackage squashfs-tools # Tools for squashfs, a highly compressed read-only filesystem for Linux.
		AddPackage xfsprogs       # XFS filesystem utilities
		# AddPackage afpfs-ng    # A client for the Apple Filing Protocol (AFP)
		# AddPackage jfsutils    # JFS filesystem utilities
		# AddPackage kbfs           # The Keybase filesystem
		# AddPackage mtools      # A collection of utilities to access MS-DOS disks
		# AddPackage mtpfs       # A FUSE filesystem that supports reading and writing from any MTP device
		# AddPackage reiserfsprogs  # Reiserfs utilities
		# AddPackage sysfsutils     # System Utilities Based on Sysfs

		# Sensors
		AddPackage lm_sensors # Collection of user space tools for general SMBus access and hardware monitoring
		CreateLink /etc/systemd/system/multi-user.target.wants/lm_sensors.service /usr/lib/systemd/system/lm_sensors.service
	fi
fi

if DetectCrypt; then
	AddPackage cryptsetup    # Userspace setup tool for transparent encryption of block devices using dm-crypt
	AddPackage device-mapper # Device mapper userspace library and tools
fi

if DetectDell; then
	AddPackage libsmbios # A library for providing access to as much BIOS information as possible
fi

# Firmware platform profile: performance on AC, balanced on battery
if [[ -e /sys/firmware/acpi/platform_profile ]]; then
	CopyFile /etc/udev/rules.d/90-platform-profile-ac.rules
fi

if DetectVirtualBox; then
	AddPackage virtualbox-guest-utils # VirtualBox Guest userspace utilities
	CreateLink /etc/systemd/system/multi-user.target.wants/vboxservice.service /usr/lib/systemd/system/vboxservice.service
fi

# Create hostname file
echo "$HOSTNAME" >"$(CreateFile /etc/hostname)"

# Maintain just one virtual console by default; keep messages
# https://wiki.archlinux.org/index.php/Getty#Have_boot_messages_stay_on_tty1
cat >"$(CreateFile /etc/systemd/system/getty@tty1.service.d/noclear.conf)" <<-EOF
	[Service]
	TTYVTDisallocate=no
EOF
CreateLink /etc/systemd/system/getty.target.wants/getty@tty1.service /usr/lib/systemd/system/getty@.service

# Arch linux enables these GPG agent systemd user sockets by default
CreateLink /etc/systemd/user/sockets.target.wants/dirmngr.socket /usr/lib/systemd/user/dirmngr.socket
CreateLink /etc/systemd/user/sockets.target.wants/gpg-agent-browser.socket /usr/lib/systemd/user/gpg-agent-browser.socket
CreateLink /etc/systemd/user/sockets.target.wants/gpg-agent-extra.socket /usr/lib/systemd/user/gpg-agent-extra.socket
CreateLink /etc/systemd/user/sockets.target.wants/gpg-agent.socket /usr/lib/systemd/user/gpg-agent.socket
CreateLink /etc/systemd/user/sockets.target.wants/gpg-agent-ssh.socket /usr/lib/systemd/user/gpg-agent-ssh.socket

# Login loggin' via Discord
## The webhook key lives in a root-only file; the script is a no-op without it.
## Managed when $DISCORD_WEBHOOK is set, otherwise left as-is on the system.
if [ -n "${DISCORD_WEBHOOK:-}" ]; then
	printf '%s\n' "$DISCORD_WEBHOOK" >"$(CreateFile /etc/loglogins.webhook 600)"
else
	IgnorePath '/etc/loglogins.webhook'
fi
cat >"$(CreateFile /etc/pam.d/loglogins 755)" <<-'EOF'
	#!/bin/sh

	[ -r /etc/loglogins.webhook ] || exit 0
	_KEY=$(cat /etc/loglogins.webhook)

	_LOGINHOST=${PAM_RHOST:-(local)}
	[ "$_LOGINHOST" != '(local)' ] && _LOGINHOST="(\`$_LOGINHOST\`)"

	curl -fsS -m 10 -X POST -H 'Content-type: application/json' \
		--data "{\"content\":\"**$(uname -n)**: ${PAM_TYPE} \`${PAM_USER:-$USER}\` $_LOGINHOST\"}" \
		"https://ptb.discord.com/api/webhooks/$_KEY" &
EOF
cat >>"$(GetPackageOriginalFile pambase /etc/pam.d/system-login)" <<-'EOF'
	session    optional   pam_exec.so          quiet /etc/pam.d/loglogins
EOF

# Network Time Protocol
CreateLink /etc/systemd/system/dbus-org.freedesktop.timesync1.service /usr/lib/systemd/system/systemd-timesyncd.service
CreateLink /etc/systemd/system/sysinit.target.wants/systemd-timesyncd.service /usr/lib/systemd/system/systemd-timesyncd.service

# Enabled by default by their packages; listed so apply doesn't disable them
CreateLink /etc/systemd/system/multi-user.target.wants/remote-fs.target /usr/lib/systemd/system/remote-fs.target
CreateLink /etc/systemd/user/sockets.target.wants/p11-kit-server.socket /usr/lib/systemd/user/p11-kit-server.socket
