if ! DetectWSL; then # No GUI in WSL
	AddPackage gdm # Display manager and login screen
	CreateLink /etc/systemd/system/display-manager.service /usr/lib/systemd/system/gdm.service

	# Keep the greeter's WirePlumber away from Bluetooth: when it hands over to
	# the user session at login, unregistering its endpoints can crash bluetoothd
	# 5.88 (double free). Side effect: no sound on the login screen.
	cat >"$(CreateFile /etc/systemd/user/wireplumber.service.d/no-greeter.conf)" <<-EOF
		[Unit]
		ConditionUser=!gdm-greeter
	EOF
fi
