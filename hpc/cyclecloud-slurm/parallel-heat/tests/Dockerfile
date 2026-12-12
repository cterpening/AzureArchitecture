FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends slurmctld slurmd slurm-client munge python3 && rm -rf /var/lib/apt/lists/*
RUN useradd --uid 12000 --create-home analyst && mkdir -p /run/munge /run/slurm /var/spool/slurmctld /var/spool/slurmd && chown munge:munge /run/munge && chown slurm:slurm /run/slurm /var/spool/slurmctld
COPY tests/slurm.conf /etc/slurm/slurm.conf
COPY tests/start.sh /opt/start.sh
COPY submit.py /opt/submit.py
COPY workload /opt/workload
RUN chmod 755 /opt/start.sh /opt/workload/run.sbatch
ENTRYPOINT ["/bin/sh","/opt/start.sh"]
