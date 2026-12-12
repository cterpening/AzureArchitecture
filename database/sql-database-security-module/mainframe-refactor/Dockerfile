FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /build
COPY pom.xml .
COPY src src
RUN mvn -q -B package dependency:copy-dependencies
FROM build AS fixture-build
COPY tests/Fixture.java .
RUN javac -cp 'target/classes:target/dependency/*' -d /build/fixture Fixture.java
FROM eclipse-temurin:17-jre AS pricing
WORKDIR /app
COPY --from=build /build/target/classes /app/classes
COPY --from=build /build/target/dependency /app/lib
USER 65532:65532
ENTRYPOINT ["java","-cp","/app/classes:/app/lib/*","sample.Pricing"]
FROM pricing AS fixture
COPY --from=fixture-build /build/fixture /app/fixture
COPY schema.sql /app/schema.sql
ENTRYPOINT ["java","-cp","/app/fixture:/app/classes:/app/lib/*","sample.Fixture"]
FROM pricing AS production
