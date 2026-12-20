#!/bin/sh
# DeltaCore OS
#
# The system-shutdown hook intentionally performs no extra power-management
# actions. systemd-shutdown is responsible for unmounting filesystems,
# detaching storage devices, and powering the machine off.
#
# Do not start delayed background jobs here: systemd waits for shutdown hooks
# to finish before proceeding with the final poweroff/reboot operation.
exit 0
