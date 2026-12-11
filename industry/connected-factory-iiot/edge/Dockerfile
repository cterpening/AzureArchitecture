FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY telemetry.py .
USER 65532:65532
ENTRYPOINT ["python", "/app/telemetry.py"]
CMD ["archive"]
