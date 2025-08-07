# Prometheus and Grafana Setup

This repository provides a simple way to run Prometheus and Grafana in containers using Podman, with flexible configuration via environment variables.

## Project Structure

Refer to the following directory layout to understand where configuration files and scripts are located. This structure will help you identify where to place your environment files, Prometheus and Grafana configurations, and persistent data mounts.

    ```
    observability-config/
    ├── README.md                     # Project documentation
    ├── env                           # Example environment variables file
    ├── .env                          # User-defined environment variables
    ├── mnt/                          # Persistent data mounts for containers
    │   ├── prometheus_data/          # Prometheus data storage (volume mount)
    │   └── grafana_data/             # Grafana data storage (volume mount)
    ├── prometheus/                   # Prometheus configuration directory
    │   └── prometheus.yml            # Main Prometheus config file
    ├── grafana/                      # Grafana configuration directory
    │   ├── grafana.ini               # Grafana server and admin settings
    │   └── provisioning/             # Grafana provisioning files
    │       ├── datasources/          # Data source configuration
    │       │   └── prometheus.yml    # Prometheus data source definition
    │       └── dashboards/           # Predefined dashboards that will be imported automatically when Grafana starts.
    │       |   └── dashboard.yml     # Dashboard configs
    │       |   └── [dashboard].json  # Dashboard exports
    │       └── alerting/             # Alerts setup
    │           └── alert-rules.yml   # Alert rules export
    │           └── contactpoints.yml # Alert emailing list export
    ├── start_containers.sh           # Script to start/recreate containers
    ```

## Setup Instructions

1. **Clone the repository.**

2. **Create and configure your environment file:**

   - Copy `.env.example` to `.env`.
   - Update the variables in `.env` as needed.

3. **Update Prometheus configuration (optional):**

   - Edit `prometheus.yml` if you need to change Prometheus settings. Changes will be available in the container immediately since this file is mounted (but restart Prometheus/API to apply them since by default prometheus reads config files only on container restart).

4. **Start or restart the containers:**
   - To launch the containers for the first time, or to restart them after a crash with the existing configuration, run:
   ```bash
   chmod +x start_containers.sh
   ./start_containers.sh
   ```

## Managing Configuration Changes

If the containers are already running, you can apply configuration changes as follows:

- **If you modify `prometheus.yml`:**

  - Reload the config without restarting the container using the Prometheus reload API :
    ```bash
    curl -X POST http://<prometheus-host>:<prometheus-port>/-/reload
    ```
  - **Alternatively, reload via the Prometheus web UI:**
    - Open the Prometheus web UI at http://<prometheus-host>:<prometheus-port>
    - Click on the **Status** menu at the top.
    - Select **Configuration**.
    - Click the **Reload** button to apply the new configuration.
    - This will reload changes from `prometheus.yml` without restarting the container.

- **If you modify environment variables in `.env` (such as volume mounts or container setup):**
  - Recreate the containers:
    ```bash
    ./start_containers.sh --recreate-container
    ```

## Managing Alerts
 - Check Interval: Alerts are checked every 15 minutes.

 - Trigger: The alert fires immediately when the condition is met.

 - Cooldown: No repeat notifications for 1 hour (repeat_interval: 1h).

 - Manual Control: Temporarily suppress notifications via the UI: Go to Alerting → Alert Rules → Select your rule → More → Silence Notification



