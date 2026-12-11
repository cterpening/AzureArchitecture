FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt && useradd --uid 10001 --create-home inference
COPY state.py module.py camera.py ./
USER 10001
CMD ["python", "-u", "module.py"]
