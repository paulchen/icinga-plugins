#!/bin/bash

ssh -o BatchMode=yes root@ccu3-webui \
	    '. /VERSION && echo "$VERSION"'

