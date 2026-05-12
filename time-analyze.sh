#!/usr/bin/env bash
tmpfile="$1"
time=$(sqlite3 $tmpfile <<EOF
  SELECT MAX(ts) - MIN(ts), MAX(utime), MAX(stime)
  FROM (
    SELECT
      ts,
      1.0 * SUM(stat_utime)
      / (SELECT value FROM meta WHERE key = 'clock_ticks') utime,
      1.0 * SUM(stat_stime)
      / (SELECT value FROM meta WHERE key = 'clock_ticks') stime
    FROM record
    WHERE stat_pid != (SELECT stat_pid FROM record WHERE record_id = 1)
    GROUP BY ts  
  )
EOF
)
time_wall=$(echo $time | cut -d '|' -f 1)
time_usr=$(echo $time | cut -d '|' -f 2)
time_sys=$(echo $time | cut -d '|' -f 3)

cpu_with=$(cat <<EOF
  WITH diff_all AS (
    SELECT
      record_id,
      ts,
      stat_pid,
      stat_utime + stat_stime - LAG(stat_utime + stat_stime) OVER (
        PARTITION BY stat_pid
        ORDER BY record_id
      ) tick_diff
    FROM record
    WHERE stat_pid != (SELECT stat_pid FROM record WHERE record_id = 1)
  ), bins AS (
    SELECT
      100 
      * SUM(tick_diff)
      / (SELECT value FROM meta WHERE key = 'clock_ticks')
      / (MAX(ts) - MIN(ts)) pct
    FROM diff_all
    GROUP BY MIN(
      CAST(
        (ts - (SELECT MIN(ts) FROM record)) 
        / (SELECT MAX(1, (MAX(ts) - MIN(ts)) / 40.0) FROM record)
        AS INT
      ), 
      39
    )   
  )
EOF
)
cpu_timeline=$(sqlite3 $tmpfile <<EOF
  $cpu_with SELECT pct FROM bins
EOF
)
cpu_minmax=$(sqlite3 $tmpfile <<EOF
  $cpu_with SELECT MIN(pct), MAX(pct) FROM bins
EOF
)
cpu_min=$(echo $cpu_minmax | cut -d '|' -f 1)
cpu_max=$(echo $cpu_minmax | cut -d '|' -f 2)

rss_timeline=$(sqlite3 $tmpfile <<EOF
  SELECT MAX(rss)
  FROM (
    SELECT ts, SUM(stat_rss) * 4.0 / 1024 rss
    FROM record
    WHERE stat_pid != (SELECT stat_pid FROM record WHERE record_id = 1)
    GROUP BY ts
  )
  GROUP BY MIN(
    CAST(
      (ts - (SELECT MIN(ts) FROM record)) 
      / (SELECT MAX(1, (MAX(ts) - MIN(ts)) / 40.0) FROM record)
      AS INT
    ), 
    39
  )    
EOF
)
rss_minmax=$(sqlite3 $tmpfile <<EOF
  SELECT MIN(rss), MAX(rss)
  FROM (
    SELECT SUM(stat_rss) * 4.0 / 1024 rss
    FROM record
    WHERE stat_pid != (SELECT stat_pid FROM record WHERE record_id = 1)
    GROUP BY ts
  )
EOF
)
rss_min=$(echo $rss_minmax | cut -d '|' -f 1)
rss_max=$(echo $rss_minmax | cut -d '|' -f 2)

export LC_NUMERIC=C
# cat <<EOF
# tracked	$(printf "%.2fs" $time_wall)
# user	$(printf "%.2fs" $time_usr)
# sys	$(printf "%.2fs" $time_sys)

# CPU timeline	$(echo $cpu_timeline | sparkline --min 0)
# CPU min-max	$(printf "%.2f%%" $cpu_min) - $(printf "%.2f%%" $cpu_max)

# RSS timeline	$(echo $rss_timeline | sparkline --min 0)
# RSS min-max	$(printf "%.2fMiB" $rss_min) - $(printf "%.2fMiB" $rss_max)
# EOF
echo "$time_wall"
echo "$rss_max"
