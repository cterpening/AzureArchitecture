FROM python:3.11-slim-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends gnucobol3 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /proof
COPY requirements.txt .
RUN pip install --disable-pip-version-check --no-cache-dir -r requirements.txt
COPY reconcile.py verify_batch.py ledger.cob ./
CMD ["python", "verify_batch.py"]
