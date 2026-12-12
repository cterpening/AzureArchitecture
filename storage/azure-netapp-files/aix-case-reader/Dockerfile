FROM maven:3.9-eclipse-temurin-17@sha256:1a352420f7aba21f5ad08df31bab55f74c013fb491f1ae8ab1dd7ff9ed698584 AS build
WORKDIR /build
COPY pom.xml .
RUN mvn -q -B dependency:copy-dependencies -DincludeScope=runtime -DoutputDirectory=/build/target-lib && \
    mvn -q -B dependency:copy-dependencies -DincludeArtifactIds=derby -DoutputDirectory=/build/source-lib
COPY CaseReader.java LoadIndex.java .
RUN javac --release 8 -d /build/source CaseReader.java && javac --release 17 -d /build/target CaseReader.java LoadIndex.java
COPY tests/Fixture.java .
RUN javac --release 8 -cp /build/source -d /build/test Fixture.java

FROM ibm-semeru-runtimes:open-8-jre@sha256:3af4bc1526713ae93870751d89205fff44b9bb87bf7a7eee18330299b0b2f351 AS reference-fixture
WORKDIR /tmp
COPY --from=build /build/source /app
COPY --from=build /build/test /app
COPY --from=build /build/source-lib /app/lib
ENTRYPOINT ["java","-cp","/app:/app/lib/*","Fixture"]

FROM registry.access.redhat.com/ubi9/openjdk-17-runtime:1.24@sha256:9249507ed7f78363dfd298beec486d71d0f5b399da03eff7715349cb50248c9c AS target
COPY --from=build /build/target /app
COPY --from=build /build/target-lib /app/lib
ENTRYPOINT ["java","-cp","/app:/app/lib/*","CaseReader"]

FROM target AS target-fixture
COPY --from=build /build/test /app
COPY schema.sql /app/schema.sql
ENTRYPOINT ["java","-cp","/app:/app/lib/*","Fixture"]

FROM target AS production
