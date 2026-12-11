FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /build
COPY pom.xml .
COPY src src
RUN mvn -q -B package dependency:copy-dependencies
FROM eclipse-temurin:17-jre AS worker
WORKDIR /app
COPY --from=build /build/target/classes /app/classes
COPY --from=build /build/target/dependency /app/lib
USER 65532:65532
ENTRYPOINT ["java","-cp","/app/classes:/app/lib/*","sample.Worker"]
FROM build AS fixture-build
COPY tests/Fixture.java /build/tests/Fixture.java
RUN mkdir -p /build/fixture && javac -cp '/build/target/classes:/build/target/dependency/*' -d /build/fixture /build/tests/Fixture.java
FROM eclipse-temurin:17-jre AS fixture
WORKDIR /app
COPY --from=fixture-build /build/target/classes /app/classes
COPY --from=fixture-build /build/target/dependency /app/lib
COPY --from=fixture-build /build/fixture /app/fixture
COPY schema.sql /app/schema.sql
USER 65532:65532
ENTRYPOINT ["java","-cp","/app/fixture:/app/classes:/app/lib/*","sample.Fixture"]
FROM worker AS production
