FROM python:3.13-slim
WORKDIR /app
COPY score.py ./
USER 10001
ENTRYPOINT ["python", "-u", "/app/score.py"]
