#!/bin/sh -e

tmpfile=$(mktemp /tmp/time-pp.XXXX)

trap "rm -f $tmpfile" EXIT

procpath watch -i1 --no-restart \
  -c "$*" \
  -c "procpath record -i0.1 -d $tmpfile --stop-without-result \
      \"$..children[?(@.stat.pid in [\$WPS1])]\""

time-analyze.sh "$tmpfile"
