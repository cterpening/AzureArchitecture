FROM python:3.11-slim-bookworm
RUN pip install --disable-pip-version-check --no-cache-dir python-tds==1.17.1
WORKDIR /opt/receipts
COPY business.py verify_watermark.py .
USER 65532:65532
CMD ["python", "business.py"]
