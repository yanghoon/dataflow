#!/usr/bin/env bash
# Delete the Local Cluster `dataflow`. All PVC data (S3, DB, registry) is lost.
set -euo pipefail
kind delete cluster --name dataflow
