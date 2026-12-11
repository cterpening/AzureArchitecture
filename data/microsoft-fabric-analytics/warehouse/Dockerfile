FROM python:3.11-slim-bookworm
WORKDIR /work
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY setup.sql sales-001.csv load.py verify.py ./
USER 65534
CMD ["python","verify.py"]
