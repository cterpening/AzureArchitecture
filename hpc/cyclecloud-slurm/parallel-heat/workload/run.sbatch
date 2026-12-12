#!/bin/bash
#SBATCH --job-name=rod-heat
#SBATCH --nodes=2
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=1
#SBATCH --time=00:05:00
set -euo pipefail
: "${HEAT_WORK:?Set the shared workload directory}"
result="$HEAT_WORK/results/$SLURM_JOB_ID"
mkdir -p "$result"
srun --kill-on-bad-exit=1 python3 "$HEAT_WORK/heat.py" task "$result"
python3 "$HEAT_WORK/heat.py" compare "$result"
