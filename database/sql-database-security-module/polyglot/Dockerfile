FROM python:3.11-slim-bookworm
WORKDIR /app
COPY requirements.txt .
RUN pip install --disable-pip-version-check --no-cache-dir -r requirements.txt
COPY service.py schema.sql ./
USER 65534
CMD ["gunicorn","--bind","0.0.0.0:8080","--workers","2","--timeout","120","service:app"]
