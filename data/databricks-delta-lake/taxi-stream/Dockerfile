FROM deltaio/delta-docker@sha256:af2cffa1db18363a3efc6f0adf42eb07f46c4d12b4cdbe2de7731f9a638aabb6
RUN mkdir -p /tmp/taxi-jars && cd /tmp/taxi-jars \
    && curl --fail --silent --show-error --location https://repo.maven.apache.org/maven2/io/delta/delta-spark_4.1_2.13/4.3.0/delta-spark_4.1_2.13-4.3.0.jar -o delta-spark.jar \
    && curl --fail --silent --show-error --location https://repo.maven.apache.org/maven2/io/delta/delta-storage/4.3.0/delta-storage-4.3.0.jar -o delta-storage.jar \
    && echo '35ae4164ee41bbfc8bdb52dcd3715ff4e1821a18c085e7a71a462e8e80e23ee5  delta-spark.jar' | sha256sum -c - \
    && echo 'd765a7144289c292e256963f810c1a4b096a8c09bdb3b0370096393b6a02b3c5  delta-storage.jar' | sha256sum -c - \
    && pip install --disable-pip-version-check --index-url https://pypi.org/simple --target /tmp/taxi-sdk azure-cosmos==4.17.1
ENV PYTHONPATH=/tmp/taxi-sdk
COPY pipeline.py test_stream.py /tmp/taxi-src/
ENTRYPOINT ["/opt/spark/bin/spark-submit", "--master", "local[2]", "--driver-memory", "3g", "--jars", "/tmp/taxi-jars/delta-spark.jar,/tmp/taxi-jars/delta-storage.jar", "/tmp/taxi-src/test_stream.py"]
