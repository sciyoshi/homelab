let
  datasource = {
    type = "prometheus";
    uid = "prometheus";
  };
  query = refId: expr: legendFormat: {
    inherit
      refId
      expr
      legendFormat
      datasource
      ;
  };
  thresholds = limit: {
    mode = "absolute";
    steps = [
      {
        color = "green";
        value = null;
      }
      {
        color = "red";
        value = limit;
      }
    ];
  };
  stat = id: title: x: w: target: defaults: {
    inherit id title datasource;
    type = "stat";
    gridPos = {
      inherit x w;
      y = 0;
      h = 4;
    };
    targets = [
      (
        target
        // {
          instant = true;
          range = false;
        }
      )
    ];
    options = {
      graphMode = "none";
      colorMode = "value";
      textMode =
        if target.legendFormat == "" then
          "value"
        else if defaults ? unit then
          "value_and_name"
        else
          "name";
    };
    fieldConfig.defaults = defaults;
  };
  age = ''time() - rustic_last_success_timestamp_seconds{backup=~"immich|tangled-knot|tranquil-pds|vaultwarden"}'';
  mediaAge = ''time() - rustic_last_success_timestamp_seconds{host="scilo",backup="immich-media"}'';
  deployment = ''label_replace((comin_deployment_info{status="failed"} * 2) or comin_deployment_info, "revision", "$1", "commit_id", "(.{8}).*")'';
  # Keep the status and commit labels, with failures above the red threshold.
  activation = query "A" deployment "{{host}} · {{status}} · {{revision}}";
in
{
  uid = "deployments-backups";
  title = "Comin and OVH backups";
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
    (stat 1 "Last activation" 0 9 activation { thresholds = thresholds 2; })
    (stat 2 "Hourly OVH backups" 9 8 (query "A" age "{{host}} · {{backup}}") {
      unit = "s";
      thresholds = thresholds 5400;
    })
    (stat 7 "Immich archive" 17 4 (query "A" mediaAge "") {
      unit = "s";
      thresholds = thresholds (36 * 3600);
    })
    (stat 3 "Firing alerts" 21 3 (query "A" ''count(ALERTS{alertstate="firing"}) or vector(0)'' "") {
      thresholds = thresholds 1;
    })
    {
      id = 4;
      title = "Comin activation history";
      type = "state-timeline";
      inherit datasource;
      gridPos = {
        x = 0;
        y = 4;
        w = 24;
        h = 7;
      };
      targets = [ activation ];
      fieldConfig.defaults = {
        thresholds = thresholds 2;
        custom.spanNulls = false;
      };
      options = {
        mergeValues = true;
        showValue = "never";
      };
    }
    {
      id = 5;
      title = "Time since successful backup";
      type = "timeseries";
      inherit datasource;
      gridPos = {
        x = 0;
        y = 11;
        w = 12;
        h = 8;
      };
      targets = [ (query "A" age "{{host}} · {{backup}}") ];
      fieldConfig.defaults = {
        unit = "s";
        min = 0;
        thresholds = thresholds 5400;
        custom.thresholdsStyle.mode = "dashed";
      };
    }
    {
      id = 6;
      title = "Alert history";
      type = "state-timeline";
      inherit datasource;
      gridPos = {
        x = 12;
        y = 11;
        w = 12;
        h = 8;
      };
      targets = [ (query "A" ''ALERTS{alertstate="firing"}'' "{{host}} {{alertname}} {{name}} {{job}}") ];
      fieldConfig.defaults = {
        color = {
          mode = "fixed";
          fixedColor = "red";
        };
        custom.spanNulls = false;
        noValue = "No firing alerts";
      };
      options = {
        mergeValues = true;
        showValue = "never";
      };
    }
  ];
}
