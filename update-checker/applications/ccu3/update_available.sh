#!/bin/bash

curl -fsSL 'https://ccu3-update.homematic.com/firmware/download?cmd=js_check_version&serial=0&product=HM-CCU3' |
	    sed -nE "s/.*setLatestVersion\('([^']+)'.*/\1/p"
echo ""

