FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py cloud.py router.py agents.json ./
USER 65532:65532
EXPOSE 8080
CMD ["uvicorn","app:create_app","--factory","--host","0.0.0.0","--port","8080"]
