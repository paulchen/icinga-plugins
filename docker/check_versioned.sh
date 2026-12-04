#!/bin/bash

DIRECTORY=`dirname $0`
CHECK_SCRIPT="$DIRECTORY/check_tags.sh"

set -o pipefail

docker ps --format '{{.Image}}' | grep -i ".*:[0-9\.A-Z\-]*$" | grep -v '\-custom' | sort | uniq | "$CHECK_SCRIPT" - | tail -n +2 > /tmp/docker-versioned.tmp

STATUS=$?

COUNT=`grep -c 'update available' /tmp/docker-versioned.tmp`

if [ "$COUNT" -eq "0" ]; then
	echo "No update available"
else
	if [ "$COUNT" -eq "1" ]; then
		echo -n "1 update available: "
	else
		echo -n "$COUNT update(s) available: "
	fi
	grep 'update available' /tmp/docker-versioned.tmp | sed -e 's/^.*\///;s/:.*$//' | sort | uniq | tr '\n' ', ' | sed -e 's/,$//'
	echo ""
fi

cat /tmp/docker-versioned.tmp

rm -f /tmp/docker-versioned.tmp

exit $STATUS

