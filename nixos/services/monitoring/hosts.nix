let
  datasource = {
    type = "prometheus";
    uid = "prometheus";
  };
  selector = ''job="node",host="$host"'';
  metric = name: "node_${name}{${selector}}";
  rate = name: "rate(${metric name}[$__rate_interval])";
  cpu = mode: ''avg(rate(node_cpu_seconds_total{${selector},mode="${mode}"}[$__rate_interval]))'';
  busy = "1 - ${cpu "idle"}";
  memory = "1 - ${metric "memory_MemAvailable_bytes"} / ${metric "memory_MemTotal_bytes"}";
  swap = "${metric "memory_SwapTotal_bytes"} - ${metric "memory_SwapFree_bytes"}";
  available = metric "filesystem_avail_bytes";
  disk = "1 - ${available} / ${metric "filesystem_size_bytes"}";
  query = refId: expr: legendFormat: {
    inherit
      datasource
      refId
      expr
      legendFormat
      ;
  };
  stat = id: x: title: expr: unit: {
    inherit id title datasource;
    type = "stat";
    gridPos = {
      inherit x;
      y = 0;
      h = 4;
      w = 4;
    };
    targets = [
      (
        (query "A" expr "")
        // {
          instant = true;
          range = false;
        }
      )
    ];
    fieldConfig.defaults = { inherit unit; };
    options = {
      graphMode = "none";
      colorMode = "none";
      textMode = "value";
    };
  };
  chart = id: x: y: title: unit: targets: {
    inherit
      id
      title
      datasource
      targets
      ;
    type = "timeseries";
    gridPos = {
      inherit x y;
      h = 8;
      w = 12;
    };
    fieldConfig.defaults = {
      inherit unit;
      min = 0;
      custom = {
        fillOpacity = 8;
        lineWidth = 2;
        spanNulls = false;
      };
    };
    options = {
      legend = {
        displayMode = "list";
        placement = "bottom";
      };
      tooltip = {
        mode = "multi";
        sort = "desc";
      };
    };
  };
in
{
  uid = "host-overview";
  title = "Host Overview";
  schemaVersion = 39;
  refresh = "30s";
  time = {
    from = "now-6h";
    to = "now";
  };
  links = [
    {
      title = "Deployments and backups";
      type = "link";
      url = "/d/deployments-backups";
    }
  ];
  templating.list = [
    {
      inherit datasource;
      name = "host";
      label = "Host";
      type = "query";
      query = ''label_values(up{job="node"}, host)'';
      refresh = 1;
      sort = 1;
      multi = false;
      includeAll = false;
    }
  ];
  panels = [
    (stat 1 0 "Uptime" "time() - ${metric "boot_time_seconds"}" "s")
    (stat 2 4 "CPU busy" busy "percentunit")
    (stat 3 8 "RAM used" memory "percentunit")
    (stat 4 12 "Swap used" swap "bytes")
    (stat 5 16 "Fullest filesystem" "max(${disk})" "percentunit")
    (stat 6 20 "Load per CPU · 5 min"
      ''${metric "load5"} / scalar(count(node_cpu_seconds_total{${selector},mode="idle"}))''
      "short"
    )
    (chart 7 0 4 "CPU time" "percentunit" [
      (query "A" busy "Busy")
      (query "B" (cpu "iowait") "I/O wait")
      (query "C" (cpu "steal") "Steal")
    ])
    (chart 8 12 4 "Load average" "short" [
      (query "A" (metric "load1") "1 min")
      (query "B" (metric "load5") "5 min")
      (query "C" (metric "load15") "15 min")
      (query "D" ''count(node_cpu_seconds_total{${selector},mode="idle"})'' "Logical CPUs")
    ])
    (chart 9 0 12 "Memory and swap" "bytes" [
      (query "A" (metric "memory_MemAvailable_bytes") "Available RAM")
      (query "B" (metric "memory_MemTotal_bytes") "Total RAM")
      (query "C" swap "Swap used")
      (query "D" (metric "memory_SwapTotal_bytes") "Total swap")
    ])
    (chart 10 12 12 "Time with tasks stalled · 5 min" "percentunit" [
      (query "A" "rate(${metric "pressure_memory_waiting_seconds_total"}[5m])" "Memory")
      (query "B" "rate(${metric "pressure_cpu_waiting_seconds_total"}[5m])" "CPU")
      (query "C" "rate(${metric "pressure_io_waiting_seconds_total"}[5m])" "I/O")
    ])
    (chart 11 0 20 "Filesystem usage" "percentunit" [ (query "A" disk "{{mountpoint}}") ])
    (chart 12 12 20 "Available disk space" "bytes" [ (query "A" available "{{mountpoint}}") ])
    (chart 13 0 28 "Disk throughput" "Bps" [
      (query "A" (rate "disk_read_bytes_total") "{{device}} read")
      (query "B" (rate "disk_written_bytes_total") "{{device}} write")
    ])
    (chart 14 12 28 "Network traffic" "bps" [
      (query "A" "8 * ${rate "network_receive_bytes_total"}" "{{device}} in")
      (query "B" "8 * ${rate "network_transmit_bytes_total"}" "{{device}} out")
    ])
  ];
}
