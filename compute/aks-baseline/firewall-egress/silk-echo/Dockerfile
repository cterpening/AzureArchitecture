FROM python:3.13-slim AS model
WORKDIR /build
RUN pip install --no-cache-dir numpy==2.5.5 onnx==1.23.2
COPY train.py .
RUN python train.py stockout.onnx

FROM python:3.13-slim
WORKDIR /app
RUN pip install --no-cache-dir numpy==2.5.5 onnxruntime==1.32.0 python-tds==1.17.1 pyOpenSSL==26.5.1 service-identity==26.1.0
COPY --from=model /build/stockout.onnx .
COPY serve.py sql_tls.py ./
USER 10001:10001
CMD ["python","serve.py"]
