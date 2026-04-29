#!/bin/bash
# Start Task Script for Linux Batch Nodes
# This script runs when a node starts and prepares the environment

set -e

echo "=========================================="
echo "Batch Node Start Task"
echo "=========================================="
echo "Node: $(hostname)"
echo "Start time: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo "User: $(whoami)"
echo "Working directory: $(pwd)"
echo "=========================================="

# Update package lists
echo "Updating package lists..."
apt-get update -qq

# Install system dependencies
echo "Installing system dependencies..."
apt-get install -y -qq \
    python3 \
    python3-pip \
    curl \
    wget \
    unzip \
    git

# Install Python packages
echo "Installing Python packages..."
pip3 install --quiet \
    numpy \
    pandas \
    requests \
    azure-storage-blob \
    azure-identity

# Create working directories
echo "Creating working directories..."
mkdir -p /mnt/batch/tasks/shared/data
mkdir -p /mnt/batch/tasks/shared/output
mkdir -p /mnt/batch/tasks/shared/logs

# Set permissions
chmod -R 777 /mnt/batch/tasks/shared

# Download application files (if needed)
# echo "Downloading application files..."
# wget -q https://example.com/app.zip -O /tmp/app.zip
# unzip -q /tmp/app.zip -d /opt/app
# chmod +x /opt/app/run.sh

# Set environment variables
echo "Setting environment variables..."
export BATCH_NODE_ID=$(hostname)
export BATCH_TASK_WORKING_DIR=/mnt/batch/tasks/workitems

# Create environment file
cat > /etc/profile.d/batch-env.sh <<EOF
export BATCH_NODE_ID=$(hostname)
export BATCH_TASK_WORKING_DIR=/mnt/batch/tasks/workitems
export PATH=\$PATH:/opt/app/bin
EOF

# Verify installations
echo "Verifying installations..."
python3 --version
pip3 --version

# System information
echo "=========================================="
echo "System Information"
echo "=========================================="
echo "OS: $(cat /etc/os-release | grep PRETTY_NAME | cut -d'"' -f2)"
echo "Kernel: $(uname -r)"
echo "CPU: $(nproc) cores"
echo "Memory: $(free -h | grep Mem | awk '{print $2}')"
echo "Disk: $(df -h / | tail -1 | awk '{print $2}')"
echo "=========================================="

echo "Node setup completed successfully"
echo "End time: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo "=========================================="

exit 0

# Made with Bob
