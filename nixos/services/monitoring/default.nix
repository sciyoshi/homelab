{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.services) grafana prometheus;
  loopback = "127.0.0.1";
  target = port: { targets = [ "${loopback}:${toString port}" ]; };
  scrape = job_name: port: {
    inherit job_name;
    static_configs = [
      ((target port) // { labels.host = config.networking.hostName; })
    ]
    ++ map (host: {
      targets = [ "${host}:${toString port}" ];
      labels.host = host;
    }) config.homelab.monitoring.peers;
  };
  # Only the monitoring server reads peer jobs. Exporters use their local jobs.
  peers = lib.genAttrs config.homelab.monitoring.peers (
    host: inputs.self.nixosConfigurations.${host}.config.homelab.rustic.backups or { }
  );
  backups = import ./backup-targets.nix pkgs (
    peers
    // {
      ${config.networking.hostName} = config.homelab.rustic.backups or { };
    }
  );
  dashboard = import ./dashboard.nix (backups.lastSuccess prometheus.retentionTime);
  hosts = import ./hosts.nix;
  dashboards = pkgs.linkFarm "grafana-dashboards" (
    map
      (d: {
        name = "${d.uid}.json";
        path = pkgs.writeText "${d.uid}.json" (builtins.toJSON d);
      })
      [
        dashboard
        hosts
      ]
  );
in
{
  imports = [ ./https.nix ];

  options.homelab.monitoring.emailFrom = lib.mkOption {
    type = lib.types.str;
    description = "Verified Resend sender address for Alertmanager.";
  };

  options.homelab.monitoring.peers = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Additional Tailscale hostnames serving Comin and Node Exporter metrics.";
  };

  config = {
    services.prometheus = {
      enable = true;
      listenAddress = loopback;
      retentionTime = "30d";
      extraFlags = [
        "--storage.tsdb.retention.size=1GB"
        "--query.max-concurrency=4"
      ];
      globalConfig = {
        scrape_interval = "30s";
        evaluation_interval = "30s";
        external_labels.host = config.networking.hostName;
      };
      scrapeConfigs = [
        {
          job_name = "alertmanager";
          static_configs = [ (target prometheus.alertmanager.port) ];
        }
        (scrape "comin" config.services.comin.exporter.port)
        (scrape "node" prometheus.exporters.node.port)
      ];

      ruleFiles = [ backups.rules ];
      alertmanagers = [ { static_configs = [ (target prometheus.alertmanager.port) ]; } ];
      alertmanager = {
        enable = true;
        listenAddress = loopback;
        extraFlags = [ "--cluster.listen-address=" ];
        configuration = {
          global = {
            smtp_smarthost = "smtp.resend.com:587";
            smtp_require_tls = true;
            smtp_auth_username = "resend";
            smtp_auth_password_file = "/run/credentials/alertmanager.service/resend";
            smtp_from = config.homelab.monitoring.emailFrom;
          };
          route = {
            receiver = "email";
            group_by = [
              "host"
              "alertname"
            ];
            group_wait = "15s";
            group_interval = "5m";
            repeat_interval = "12h";
          };
          receivers = [
            {
              name = "email";
              email_configs = [
                {
                  to = config.security.acme.defaults.email;
                  send_resolved = true;
                  html = ''
                    {{ range .Alerts }}
                    <h3>{{ .Status | toUpper }} · {{ .Annotations.summary }}</h3>
                    {{ with .Annotations.description }}<p>{{ . }}</p>{{ end }}
                    {{ end }}
                    <a href="${grafana.settings.server.root_url}d/${dashboard.uid}">Deployments and backups</a> · <a href="${grafana.settings.server.root_url}d/${hosts.uid}?var-host={{ .CommonLabels.host }}">Host overview</a>
                  '';
                }
              ];
            }
          ];
        };
      };
    };

    sops.secrets.resend_api_key.restartUnits = [ "alertmanager.service" ];
    # A stable owner lets impermanence bind mount Alertmanager's notification log and silences.
    users.groups.alertmanager = { };
    users.users.alertmanager = {
      isSystemUser = true;
      group = "alertmanager";
    };
    systemd.services.alertmanager.serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = "alertmanager";
      LoadCredential = "resend:${config.sops.secrets.resend_api_key.path}";
    };

    services.grafana = {
      enable = true;
      declarativePlugins = [ pkgs.grafanaPlugins.prometheus ];
      settings = {
        server = {
          http_addr = loopback;
          http_port = 3001; # Tranquil uses 3000.
          root_url = "https://${grafana.settings.server.domain}/";
          enforce_domain = true;
        };
        security = {
          cookie_secure = true;
          secret_key = "$__file{${grafana.dataDir}/secret-key}";
          admin_password = "$__file{${grafana.dataDir}/admin-password}";
        };
        analytics.reporting_enabled = false;
        dashboards.default_home_dashboard_path = "${dashboards}/${dashboard.uid}.json";
      };
      provision = {
        enable = true;
        datasources.settings.datasources = [
          {
            name = "Prometheus";
            type = "prometheus";
            uid = "prometheus";
            isDefault = true;
            url = "http://${loopback}:${toString prometheus.port}";
            jsonData.timeInterval = prometheus.globalConfig.scrape_interval;
          }
        ];
        dashboards.settings.providers = [ { options.path = dashboards; } ];
      };
    };

    systemd.services.grafana.preStart = ''
      umask 077
      for key in secret-key admin-password; do
        if ! test -s "$key"; then
          ${pkgs.openssl}/bin/openssl rand -hex 32 > "$key.tmp"
          mv "$key.tmp" "$key"
        fi
      done
    '';

    environment.persistence = lib.mkIf (config.fileSystems ? "/persist") {
      "/persist".directories = [
        {
          directory = "/var/lib/${prometheus.stateDir}";
          user = "prometheus";
          group = "prometheus";
          mode = "0700";
        }
        {
          directory = "/var/lib/alertmanager";
          user = "alertmanager";
          group = "alertmanager";
          mode = "0700";
        }
        {
          directory = grafana.dataDir;
          user = "grafana";
          group = "grafana";
          mode = "0700";
        }
      ];
    };
  };
}
