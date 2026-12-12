FROM python:3.11-slim-bookworm
RUN pip install --disable-pip-version-check --no-cache-dir redis==6.4.0 gunicorn==23.0.0
WORKDIR /app
COPY dispatch.py ./
USER 65532:65532
EXPOSE 8080
CMD ["gunicorn","--bind","0.0.0.0:8080","--workers","2","--access-logfile","-","dispatch:application"]
