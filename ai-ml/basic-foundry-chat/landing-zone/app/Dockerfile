FROM mirror.gcr.io/library/python:3.13-alpine@sha256:b47659d21a60135f52f162f9a9234784dcef99bdbaf6cd57c8486bfd0eddb29d
WORKDIR /app
COPY requirements.txt .
ARG PIP_NO_INDEX=0
ARG PIP_FIND_LINKS
RUN --mount=type=bind,source=.,target=/context pip install --no-cache-dir -r requirements.txt
COPY web.py probe.py ./
COPY templates templates
USER 65532:65532
ENV PYTHONDONTWRITEBYTECODE=1
ENTRYPOINT ["gunicorn","--bind","0.0.0.0:8000","--workers","2","--timeout","75","web:create_app()"]
