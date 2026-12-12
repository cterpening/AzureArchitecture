FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY journal.py specialists.py service.py runtime.py ./
USER 65532:65532
EXPOSE 8080
CMD ["uvicorn", "runtime:create_app", "--factory", "--host", "0.0.0.0", "--port", "8080"]
