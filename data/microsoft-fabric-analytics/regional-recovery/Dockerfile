FROM python:3.11-slim-bookworm
WORKDIR /app
COPY warehouse/requirements.txt /app/warehouse/requirements.txt
COPY regional-recovery/requirements.txt /app/regional-recovery/requirements.txt
RUN pip install --no-cache-dir -r /app/regional-recovery/requirements.txt
COPY warehouse /app/warehouse
COPY regional-recovery /app/regional-recovery
USER 65534
WORKDIR /app/regional-recovery
ENTRYPOINT ["python","fixture.py"]
