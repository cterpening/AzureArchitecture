FROM mirror.gcr.io/library/python:3.13-alpine@sha256:b47659d21a60135f52f162f9a9234784dcef99bdbaf6cd57c8486bfd0eddb29d
ARG RELEASE
RUN test -n "$RELEASE"
ENV RELEASE=$RELEASE PYTHONDONTWRITEBYTECODE=1
COPY app.py /app/app.py
USER 65532:65532
ENTRYPOINT ["python", "/app/app.py"]
