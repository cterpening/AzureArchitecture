# Azure Batch Examples

This directory contains example scripts and configurations for working with Azure Batch.

## Contents

- `simple-batch-job.py` - Python script for submitting a simple batch job
- `task-processor.py` - Example task processing script
- `start-task.sh` - Example start task script for Linux nodes
- `start-task.ps1` - Example start task script for Windows nodes

## Prerequisites

- Azure CLI installed and configured
- Python 3.10+ for the Python examples
- A Batch account with shared-key authentication and an existing pool with a supported node image. The default task runs Bash on Linux. Supply a Windows command with `--command` for a Windows pool.
- A storage account with input/output containers for the optional blob helpers

## Setup

### Install Python Dependencies

```bash
python -m pip install -r requirements.txt
python -m unittest discover -s tests -v
```

The job example uses `BatchServiceClient` from Azure Batch 14.2.0. Microsoft changed the client API in version 15 and schedules retirement of the service API used by 14.2.0 for June 1, 2028. The tests exercise the installed SDK with local service responses. [SDK migration notes](https://learn.microsoft.com/en-us/python/api/overview/azure/batch-readme) · [Batch retirement schedule](https://github.com/Azure/Batch/issues/140)

### Configure Environment Variables

```bash
export BATCH_ACCOUNT_NAME="your-batch-account"
export BATCH_ACCOUNT_URL="https://your-batch-account.eastus.batch.azure.com"
export BATCH_ACCOUNT_KEY="your-batch-account-key"
# Optional for the blob input/output helpers
export STORAGE_ACCOUNT_NAME="your-storage-account"
export STORAGE_ACCOUNT_KEY="your-storage-account-key"
```

Pass the pool's data-plane name for `--pool-id`. Terraform exposes it in `batch_pool_name` and Bicep in `batchPoolName`. The optional Python blob helpers sign access to existing inputs and the output container for 24 hours. Allow enough time for queuing and execution when using them.

## Usage Examples

### 1. Submit Simple Batch Job

```bash
python simple-batch-job.py \
  --job-id my-job-001 \
  --pool-id batch-pool \
  --task-count 10 --monitor
```

The script enables automatic job termination after submitting all tasks. With `--monitor`, a failed task or a timeout returns exit code 1 and preserves the job for inspection. The default timeout is 30 minutes. Set `--timeout-minutes` to adjust it. `--cleanup` also waits for successful completion before requesting deletion. [Azure Batch job lifecycle](https://learn.microsoft.com/en-us/azure/batch/jobs-and-tasks)

### 2. Upload Input Files

```bash
# Upload files to input container
az storage blob upload-batch \
  --account-name $STORAGE_ACCOUNT_NAME \
  --destination input \
  --source ./input-data/
```

### 3. Monitor Job Progress

```bash
# List jobs
az batch job list \
  --account-name $BATCH_ACCOUNT_NAME

# Show job details
az batch job show \
  --job-id my-job-001 \
  --account-name $BATCH_ACCOUNT_NAME

# List tasks in job
az batch task list \
  --job-id my-job-001 \
  --account-name $BATCH_ACCOUNT_NAME
```

### 4. Download Output Files

```bash
# Download output files
az storage blob download-batch \
  --account-name $STORAGE_ACCOUNT_NAME \
  --source output \
  --destination ./output-data/
```

### 5. Clean Up

```bash
# Delete job
az batch job delete \
  --job-id my-job-001 \
  --account-name $BATCH_ACCOUNT_NAME \
  --yes
```

## Example Scenarios

### Scenario 1: Data Processing Pipeline

Process multiple data files in parallel:

```python
# Create job
job_id = "data-processing-001"
pool_id = "batch-pool"

# Add tasks for each input file
for i, input_file in enumerate(input_files):
    task_id = f"task-{i:04d}"
    command = f"/bin/bash -c 'python process_data.py {input_file}'"
    # Add task to job
```

### Scenario 2: Video Transcoding

Transcode video files using FFmpeg:

```python
# Task command for video transcoding
command = (
    "/bin/bash -c '"
    "ffmpeg -i input.mp4 "
    "-c:v libx264 -preset medium -crf 23 "
    "-c:a aac -b:a 128k "
    "output.mp4'"
)
```

### Scenario 3: Machine Learning Training

Distribute ML model training across nodes:

```python
# Task command for ML training
command = (
    "/bin/bash -c '"
    "python train_model.py "
    "--data-path /mnt/batch/tasks/shared/data "
    "--model-output /mnt/batch/tasks/shared/models "
    "--epochs 100'"
)
```

### Scenario 4: Image Processing

Process images in batch:

```python
# Task command for image processing
command = (
    "/bin/bash -c '"
    "python process_images.py "
    "--input-dir /mnt/batch/tasks/shared/input "
    "--output-dir /mnt/batch/tasks/shared/output "
    "--operation resize "
    "--width 800 --height 600'"
)
```

## Auto-Scaling Examples

### Formula 1: Scale Based on Pending Tasks

```
startingNumberOfVMs = 1;
maxNumberofVMs = 10;
pendingTaskSamplePercent = $PendingTasks.GetSamplePercent(180 * TimeInterval_Second);
pendingTaskSamples = pendingTaskSamplePercent < 70 ? startingNumberOfVMs : avg($PendingTasks.GetSample(180 * TimeInterval_Second));
$TargetDedicatedNodes=min(maxNumberofVMs, pendingTaskSamples);
$NodeDeallocationOption = taskcompletion;
```

### Formula 2: Scale Based on CPU Usage

```
startingNumberOfVMs = 1;
maxNumberofVMs = 25;
$averageNodeCPU = avg($CPUPercent.GetSample(TimeInterval_Minute * 10));
$TargetDedicatedNodes = min(maxNumberofVMs, $averageNodeCPU > 70 ? $CurrentDedicatedNodes + 1 : $CurrentDedicatedNodes);
$NodeDeallocationOption = taskcompletion;
```

### Formula 3: Time-Based Scaling

```
$curTime = time();
$workHours = $curTime.hour >= 8 && $curTime.hour < 18;
$isWeekday = $curTime.weekday >= 1 && $curTime.weekday <= 5;
$isWorkingTime = $workHours && $isWeekday;
$TargetDedicatedNodes = $isWorkingTime ? 10 : 2;
$NodeDeallocationOption = taskcompletion;
```

## Start Task Examples

### Linux Start Task

Install dependencies on node startup:

```bash
#!/bin/bash
set -e

# Update package lists
apt-get update

# Install Python packages
pip install numpy pandas scikit-learn

# Download application files
wget https://example.com/app.zip
unzip app.zip -d /opt/app

# Set permissions
chmod +x /opt/app/run.sh

echo "Node setup complete"
```

### Windows Start Task

```powershell
# Install Chocolatey
Set-ExecutionPolicy Bypass -Scope Process -Force
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
iex ((New-Object System.Net.WebClient).DownloadString('https://chocolatey.org/install.ps1'))

# Install Python
choco install python -y

# Install packages
pip install numpy pandas

Write-Host "Node setup complete"
```

## Application Packages

### Create Application Package

```bash
# Create application
az batch application create \
  --resource-group rg-batch-dev \
  --name $BATCH_ACCOUNT_NAME \
  --application-name myapp

# Package your application
zip -r myapp-1.0.zip ./app/

# Upload package
az batch application package create \
  --resource-group rg-batch-dev \
  --name $BATCH_ACCOUNT_NAME \
  --application-name myapp \
  --version 1.0 \
  --package-file myapp-1.0.zip

# Set default version
az batch application set \
  --resource-group rg-batch-dev \
  --name $BATCH_ACCOUNT_NAME \
  --application-name myapp \
  --default-version 1.0
```

### Use Application Package in Task

```python
from azure.batch import models

task = models.TaskAddParameter(
    id='task-001',
    command_line='/bin/bash -c "$AZ_BATCH_APP_PACKAGE_myapp_1_0/run.sh"',
    application_package_references=[
        models.ApplicationPackageReference(
            application_id='myapp',
            version='1.0'
        )
    ]
)
```

## Container Tasks

### Run Task in Docker Container

```python
from azure.batch import models

# Container configuration
container_settings = models.TaskContainerSettings(
    image_name='myregistry.azurecr.io/myapp:latest',
    container_run_options='--rm'
)

# Create task with container
task = models.TaskAddParameter(
    id='container-task-001',
    command_line='/app/process.sh',
    container_settings=container_settings
)
```

## Monitoring and Debugging

### View Task Output

```bash
# Get task file list
az batch task file list \
  --job-id my-job-001 \
  --task-id task-0001 \
  --account-name $BATCH_ACCOUNT_NAME

# Download stdout
az batch task file download \
  --job-id my-job-001 \
  --task-id task-0001 \
  --file-path stdout.txt \
  --destination ./stdout.txt \
  --account-name $BATCH_ACCOUNT_NAME

# Download stderr
az batch task file download \
  --job-id my-job-001 \
  --task-id task-0001 \
  --file-path stderr.txt \
  --destination ./stderr.txt \
  --account-name $BATCH_ACCOUNT_NAME
```

### Remote Desktop to Node (Windows)

```bash
# Get RDP file
az batch pool node remote-desktop \
  --pool-id batch-pool \
  --node-id tvm-123456 \
  --account-name $BATCH_ACCOUNT_NAME \
  --destination node.rdp
```

### SSH to Node (Linux)

```bash
# Get node IP
az batch pool node show \
  --pool-id batch-pool \
  --node-id tvm-123456 \
  --account-name $BATCH_ACCOUNT_NAME \
  --query "ipAddress"

# SSH to node
ssh azureuser@<node-ip>
```

## Best Practices

1. **Task Granularity**: Keep tasks small and focused (5-15 minutes each)
2. **Error Handling**: Implement retry logic and error handling in task scripts
3. **Resource Files**: Use resource files to download dependencies efficiently
4. **Output Files**: Upload output files to storage for persistence
5. **Monitoring**: Enable diagnostics and monitor task completion rates
6. **Cost Optimization**: Use low-priority VMs for non-time-critical workloads
7. **Auto-Scaling**: Configure auto-scaling to optimize costs and performance
8. **Application Packages**: Use application packages for consistent deployments
9. **Container Images**: Use containers for complex dependencies
10. **Clean Up**: Delete completed jobs and unused pools to reduce costs

## Troubleshooting

### Common Issues

1. **Task Fails Immediately**
   - Check task command syntax
   - Verify application packages are uploaded
   - Review stderr.txt for error messages

2. **Node Allocation Fails**
   - Check quota limits
   - Verify VM size availability in region
   - Review pool configuration

3. **Storage Access Issues**
   - Verify storage account keys
   - Check firewall rules
   - Ensure containers exist

4. **Performance Issues**
   - Monitor CPU and memory usage
   - Adjust task concurrency
   - Consider larger VM sizes

## Additional Resources

- [Azure Batch Documentation](https://learn.microsoft.com/en-us/azure/batch/)
- [Azure Batch Python SDK](https://learn.microsoft.com/en-us/python/api/overview/azure/batch)
- [Batch Best Practices](https://learn.microsoft.com/en-us/azure/batch/best-practices)
- [Auto-Scaling Formulas](https://learn.microsoft.com/en-us/azure/batch/batch-automatic-scaling)
