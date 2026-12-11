FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt && useradd --uid 10001 --create-home sensor
COPY sensor.py schema.sql ./
USER 10001
ENTRYPOINT ["python", "-u", "sensor.py"]
