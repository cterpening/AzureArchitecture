FROM apache/spark:3.5.5-python3@sha256:39321d67b23e2e0953f81b60778f74bf40c40a18dfb0e881e6a38593af60afa1
USER root
RUN cd /opt/spark/jars && python3 -c "from urllib.request import urlretrieve as get; base='https://repo.maven.apache.org/maven2/'; get(base+'io/delta/delta-spark_2.12/3.2.1/delta-spark_2.12-3.2.1.jar','delta-spark.jar'); get(base+'io/delta/delta-storage/3.2.1/delta-storage-3.2.1.jar','delta-storage.jar'); get(base+'org/apache/spark/spark-avro_2.12/3.5.5/spark-avro_2.12-3.5.5.jar','spark-avro.jar')" \
    && echo '088e187da689a347a6a8556dcb22318e3dfcfb995d807f5e2c19b4d0a7ee9499  delta-spark.jar' | sha256sum -c - \
    && echo '4dcc179fc4076bda5060a4038f979c53e1f5916cf04971e28f9441db390763c7  delta-storage.jar' | sha256sum -c - \
    && echo '16815c7ae6e68eb8f097c3987737689a20fb9cd8718f1c6cce72b76008a94d06  spark-avro.jar' | sha256sum -c - \
    && python3 -m pip install --no-cache-dir --no-deps delta-spark==3.2.1
COPY capture_to_delta.py verify_stream.py /opt/cdc/
USER 185
ENTRYPOINT ["/opt/spark/bin/spark-submit", "--master", "local[2]", "--driver-memory", "2g", "/opt/cdc/verify_stream.py"]
