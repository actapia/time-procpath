#!/usr/bin/env bash
tmpfile=$(mktemp /tmp/time-pp.XXXX)
trap "rm -f $tmpfile" EXIT
set -x
set -e
did="$(sudo docker run "$@")"
pid="$(sudo docker inspect -f '{{.State.Pid}}' "$did")"
procpath record -i0.1 -d "$tmpfile" --stop-without-result "$..children[?(@.stat.pid in [$pid])]"
time-analyze.sh "$tmpfile"
