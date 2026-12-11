FROM python:3.11-slim-bookworm
WORKDIR /proof
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt dnslib==0.9.26 cryptography==46.0.4
COPY verify_client.py .
COPY tests/fixture.py .
ENTRYPOINT ["python","fixture.py"]
