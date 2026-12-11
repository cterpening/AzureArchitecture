FROM python:3.11-slim-bookworm
RUN pip install --disable-pip-version-check --no-cache-dir python-tds==1.17.1
WORKDIR /app
COPY activities.json azure-sql.sql reconcile.py ./
COPY tests/verify.py .
USER 65532:65532
CMD ["python", "verify.py"]
