lastSuccess:
let
  datasource = {
    type = "prometheus";
    uid = "prometheus";
  };
  tableQuery = instant: expr: {
    inherit datasource expr instant;
    refId = "A";
    format = "table";
    range = !instant;
  };

  # Comin exposes one series per revision. Pick the newest scrape per host
  # during transitions, then pivot the SHA labels into one lane per host.
  activation = ''topk by (host) (1, timestamp(comin_deployment_info{job="comin",status="done"} == 1))'';
  # Match colors across hosts and shorten the displayed SHA only. Data
  # links still receive the full commit ID.
  revision = prefix: color: {
    type = "regex";
    options = {
      pattern = "^([${prefix}][0-9a-f]{7}).*$";
      result = {
        inherit color;
        text = "$1";
      };
    };
  };
in
{
  uid = "deployments-backups";
  title = "Deployments and backups";
  links = [
    {
      title = "Host Overview";
      type = "link";
      url = "/d/host-overview";
    }
  ];
  schemaVersion = 39;
  refresh = "30s";
  time = {
    from = "now-24h";
    to = "now";
  };
  panels = [
    {
      id = 4;
      title = "Comin activations";
      description = "Click a revision to open its GitHub link. Times reflect successful deployments observed by Prometheus.";
      type = "state-timeline";
      maxDataPoints = 3000;
      inherit datasource;
      gridPos = {
        x = 0;
        y = 0;
        w = 24;
        h = 7;
      };
      targets = [ (tableQuery false activation) ];
      transformations = [
        {
          id = "sortBy";
          options.sort = [ { field = "Time"; } ];
        }
        {
          id = "groupingToMatrix";
          options = {
            columnField = "host";
            rowField = "Time";
            valueField = "commit_id";
            emptyValue = "null";
          };
        }
        {
          id = "convertFieldType";
          options.conversions = [
            {
              targetField = "Time\\host";
              destinationType = "time";
            }
          ];
        }
      ];
      fieldConfig.defaults = {
        mappings = [
          (revision "0-2" "blue")
          (revision "3-5" "purple")
          (revision "6-8" "green")
          (revision "9-b" "dark-purple")
          (revision "c-d" "dark-green")
          (revision "e-f" "dark-blue")
        ];
        links = [
          {
            title = "View commit on GitHub";
            url = "https://github.com/sciyoshi/homelab/commit/\${__value.raw}";
            targetBlank = true;
          }
        ];
        custom = {
          spanNulls = false;
          lineWidth = 1;
          fillOpacity = 70;
        };
      };
      options = {
        mergeValues = true;
        showValue = "auto";
        alignValue = "center";
        legend.showLegend = false;
        tooltip.mode = "single";
      };
    }
    {
      id = 5;
      title = "Last successful OVH backups";
      type = "table";
      inherit datasource;
      gridPos = {
        x = 0;
        y = 7;
        w = 24;
        h = 10;
      };
      targets = [ (tableQuery true lastSuccess) ];
      transformations = [
        {
          id = "organize";
          options = {
            excludeByName.Time = true;
            indexByName = {
              host = 0;
              backup = 1;
              Value = 2;
            };
            renameByName = {
              host = "Host";
              backup = "Backup";
              Value = "Last success";
            };
          };
        }
      ];
      fieldConfig.overrides = [
        {
          matcher = {
            id = "byName";
            options = "Last success";
          };
          properties = [
            {
              id = "unit";
              value = "time:YYYY-MM-DD HH:mm:ss";
            }
            {
              id = "mappings";
              value = [
                {
                  type = "value";
                  options."0".text = "No success recorded";
                }
              ];
            }
          ];
        }
      ];
      options.sortBy = [
        {
          displayName = "Host";
          desc = false;
        }
      ];
    }
  ];
}
