#!/bin/bash

# Load the environment variables from the .env file
if [ -f .env ]; then
  export $(cat .env | grep -v '#' | xargs)
else
  echo ".env file not found!"
  exit 1
fi

PROMETHEUS_PORT=${PROMETHEUS_PORT:-9090}
GRAFANA_PORT=${GRAFANA_PORT:-3000}
PROMETHEUS_DATA=${PROMETHEUS_DATA:-"$(pwd)/mnt/prometheus_data"}
GRAFANA_DATA=${GRAFANA_DATA:-"$(pwd)/mnt/grafana_data"}
PROMETHEUS_CONFIG="${PROMETHEUS_CONFIG_PATH:-$(pwd)/prometheus/prometheus.yml}"
GRAFANA_CONFIG="${GRAFANA_CONFIG_PATH:-$(pwd)/grafana/grafana.ini}"
GRAFANA_PROVISIONING_PATH="${GRAFANA_PROVISIONING_PATH:-$(pwd)/grafana/provisioning}"
GRAFANA_DATASOURCE_PROMETHEUS_PROVISIONING="${GRAFANA_PROVISIONING_PATH}/datasources/prometheus.yml"
GRAFANA_CONTACTS_PROVISIONING="${GRAFANA_PROVISIONING_PATH}/alerting/contactpoints.yaml"

if [ ! -d "$PROMETHEUS_DATA" ]; then
  echo "Creating Prometheus data directory at $PROMETHEUS_DATA..."
  mkdir -p "$PROMETHEUS_DATA"
fi

if [ ! -d "$GRAFANA_DATA" ]; then
  echo "Creating Grafana data directory at $GRAFANA_DATA..."
  mkdir -p "$GRAFANA_DATA"
fi

# Create a temporary directory for storing the env substituted config files
TEMP_DIR="./tmp"
mkdir -p "$TEMP_DIR/grafana/provisioning"
rm -rf "$TEMP_DIR/grafana/provisioning/*"
cp -r "$GRAFANA_PROVISIONING_PATH"/* "$TEMP_DIR/grafana/provisioning"

# Substitute environment variables in config files
envsubst < "$PROMETHEUS_CONFIG" > "$TEMP_DIR/prometheus.yml"
envsubst < "$GRAFANA_CONFIG" > "$TEMP_DIR/grafana.ini"
envsubst < "$GRAFANA_DATASOURCE_PROMETHEUS_PROVISIONING" > "$TEMP_DIR/grafana/provisioning/datasources/prometheus.yml"
envsubst < "$GRAFANA_CONTACTS_PROVISIONING" > "$TEMP_DIR/grafana/provisioning/alerting/contactpoints.yaml"

restart_container_with_new_config() {
  CONTAINER_NAME=$1
  IMAGE_NAME=$2
  PORT_MAPPING=$3
  VOLUME_MAPPING=$4
  CONFIG_MAPPING=$5
  GRAFANA_PROVISIONING_MAPPING=$6

  CONTAINER_EXISTS=$(podman ps -a --filter "name=$CONTAINER_NAME" --format "{{.Names}}" | grep -w "$CONTAINER_NAME")
  if [[ "$RECREATE_CONTAINER" == "true" && -n "$CONTAINER_EXISTS" ]]; then
    echo "$CONTAINER_NAME container exists and user wants to recreate container, so stopping and removing the existing container"
    podman stop $CONTAINER_NAME > /dev/null
    podman rm $CONTAINER_NAME > /dev/null
  fi

  if [[ "$RECREATE_CONTAINER" == "false" && -n "$CONTAINER_EXISTS" ]]; then
    echo "$CONTAINER_NAME container exists. Restarting it..."
    podman start $CONTAINER_NAME
    return 0
  else
    echo "Starting a new $CONTAINER_NAME container with new configurations..."

    CMD="podman run -d --name $CONTAINER_NAME -p $PORT_MAPPING"

    if [ -n "$VOLUME_MAPPING" ]; then
        CMD="$CMD -v $VOLUME_MAPPING"
    fi

    if [ -n "$CONFIG_MAPPING" ]; then
        CMD="$CMD -v $CONFIG_MAPPING"
    fi

    if [ -n "$GRAFANA_PROVISIONING_MAPPING" ]; then
        CMD="$CMD -v $GRAFANA_PROVISIONING_MAPPING"
    fi
    
    CMD="$CMD $IMAGE_NAME"

    echo "Running container with the following command: $CMD"
    eval $CMD > /dev/null
  fi
}

RECREATE_CONTAINER=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --recreate-container)
      RECREATE_CONTAINER=true
      shift
      ;;
    *)
      shift
      ;;
  esac
done

restart_container_with_new_config \
  "prometheus" \
  "prom/prometheus" \
  "$PROMETHEUS_PORT:9090" \
  "$PROMETHEUS_DATA:/prometheus" \
  "$TEMP_DIR/prometheus.yml:/etc/prometheus/prometheus.yml" \
  ""

restart_container_with_new_config \
  "grafana" \
  "grafana/grafana" \
  "$GRAFANA_PORT:3000" \
  "$GRAFANA_DATA:/var/lib/grafana" \
  "$TEMP_DIR/grafana.ini:/etc/grafana/grafana.ini" \
  "$TEMP_DIR/grafana/provisioning:/etc/grafana/provisioning"

if podman ps | grep -q "prometheus"; then
  echo "Prometheus is running on port $PROMETHEUS_PORT."
  echo "Visit Prometheus at http://localhost:$PROMETHEUS_PORT"
else
  echo "Failed to start Prometheus."
fi

if podman ps | grep -q "grafana"; then
  echo "Grafana is running on port $GRAFANA_PORT."
  echo "Visit Grafana at http://localhost:$GRAFANA_PORT"
else
  echo "Failed to start Grafana."
fi
