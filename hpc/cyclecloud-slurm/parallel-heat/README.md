# Run a two-node heat-conduction sweep with Slurm

A Slurm allocation assigns twelve boundary-condition pairs to two CPU nodes. Each rank solves the same one-dimensional heat equation for its assigned cases and writes a result file on shared storage. The submit node recomputes the cases in serial and checks all 396 grid values, rank completeness and distinct worker hostnames. [Azure HPC guide](https://learn.microsoft.com/en-us/azure/architecture/guide/compute/high-performance-computing)

## Select the cluster and storage

Use a configured Slurm cluster with a CPU partition that can allocate two distinct nodes, Python 3, and matching user and group IDs on the submit host and workers. The starter's base VM and SMB share provide management infrastructure. Installing CycleCloud, importing its Slurm template, configuring a cluster identity, and starting its nodes are separate steps for a new cluster. The job also runs on an existing Slurm installation. [CycleCloud Slurm project](https://github.com/Azure/cyclecloud-slurm)

The optional profile provisions a 100-GiB Azure NetApp Files NFSv4.1 volume in an existing regional capacity pool and delegated subnet. Supply `heat_volume` in Terraform or `heatVolume` in Bicep, in either the native or AVM starter. Choose the capacity pool's actual service level (Standard, Premium or Ultra), volume name, pool resource ID, delegated subnet resource ID, private bootstrap host address and bounded worker subnet CIDR. The exported volume ID identifies the new resource. Capacity pool availability, subscription registration, available throughput and the route from every cluster node require verification in the target region. [Azure NetApp Files export policies](https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-configure-export-policy)

The first export rule grants root access to one trusted bootstrap host. The worker subnet has read/write access with root squashing. Restrict private network access to these trusted hosts. Retrieve the volume's actual mount target after provisioning. Mount the same export at the same path on every node, using the Azure mount instructions and NFSv4.1. On the bootstrap host create a project directory owned by the workload's shared POSIX group. For example, `install -d -m 0770 -o <uid> -g <gid> /mnt/heat/engineering`. Confirm the job identity can create and read files from both nodes. [Mount an Azure NetApp Files volume](https://learn.microsoft.com/en-us/azure/azure-netapp-files/azure-netapp-files-mount-unmount-volumes-for-virtual-machines)

## Submit and check

On the submit host run `python3 submit.py /mnt/heat/engineering --partition <cpu-partition>`. The script creates a fresh working directory, submits [run.sbatch](workload/run.sbatch) and waits for its exit code. Slurm records job output and rank files beneath that job's directory. The comparison fails if a rank is missing, both ranks run on the same host or any temperature differs. Keep the job ID, allocated nodes, elapsed time and results for reproducibility.

From this directory, run the same workload with a local Slurm controller, two workers and a job-owned shared volume:

```sh
docker build -f tests/Dockerfile -t slurm-rod-drill:local .
python tests/verify.py
python tests/check_storage.py --bicep bicep
```

The local scheduler test runs the job as an unprivileged user and changes one output value to verify that reconciliation rejects it. Bicep snapshots and Terraform plans check the Azure storage profile in both starter variants. An Azure pilot is needed for actual capacity allocation, NFS permissions across real nodes, queue latency and throughput.
