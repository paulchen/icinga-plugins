#!/bin/bash

usage() {
	echo "Usage: check_certlist.sh -d <directory> -w <days> -c <days> [-g]" >&2
	exit 3
}
log() {
	MESSAGE="$1"
	TIMESTAMP=`date +"%Y-%m-%d %H:%M:%S"`
	echo "[$TIMESTAMP] $MESSAGE"
}

DEBUG=0
while getopts ":d:w:c:g" opt; do
	case $opt in
		d)
			DIRECTORY=$OPTARG
			;;

		w)
			WARNING_DAYS=$OPTARG
			;;

		c)
			CRITICAL_DAYS=$OPTARG
			;;

		g)
			DEBUG=1
			;;

		\?)
			usage
			;;
	esac
done

if [ "$DIRECTORY" == "" ] || [ "$WARNING_DAYS" == "" ] || [ "$CRITICAL_DAYS" == "" ]; then
	usage
fi

SCRIPT=/opt/check_ssl_cert/check_ssl_cert
TMPDIR=/tmp/check_ssl_cert

mkdir -p "$TMPDIR"

STATUS=0
for FILE in $DIRECTORY/port_*; do
	if [[ $FILE =~ \.example$ ]]; then
		continue;
	fi

	PORT=`echo $FILE | sed -e "s/^.*_//g";`

	if [[ ! "$PORT" =~ ^[0-9]+$ ]]; then
		echo "Port $PORT is invalid"
		exit 3
	fi

	if [[ ! -f "$FILE" ]] || ! exec {fd}< "$FILE"; then
		echo "Cannot open file: $FILE"
		exit 3
	fi

	while IFS= read -r -u "$fd" line || [[ -n "$line" ]]; do
		# Skip comment lines
		[[ "$line" =~ ^[[:space:]]*# ]] && continue

		# Split line into hostnames
		read -r -a HOSTS <<< "$line"

		for HOST in "${HOSTS[@]}"; do
			PARAMS=""
			if [ "$DEBUG" -eq 1 ]; then
				log "Checking $HOST:$PORT..."
#				PARAMS="-v -d"
			fi
			RESULT=`bash $SCRIPT -H $HOST -p $PORT -w $WARNING_DAYS -c $CRITICAL_DAYS --temp "$TMPDIR" $PARAMS`
			ERRORCODE=$?
			if [ "$DEBUG" -eq 1 ]; then
				log "Error Code: $ERRORCODE, $RESULT"
			fi	

			if [ "$ERRORCODE" -gt 0 ]; then
				if [ "$ERRORCODE" -gt "$STATUS" ]; then
					STATUS=$ERRORCODE
				fi

				echo -n "$HOST:$PORT - $RESULT; "
			fi
		done
	done

	exec {fd}<&-
done

if [ "$STATUS" -eq 0 ]; then
	echo "All certificates are valid"
fi

echo ""

exit $STATUS

