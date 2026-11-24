# Spring Boot backend (compose.full.yaml). Build: a Maven wrapper a konténerben, tesztek nélkül.
FROM eclipse-temurin:25-jdk AS build
WORKDIR /src
COPY .mvn .mvn
COPY mvnw pom.xml ./
# Windows-checkoutnál a mvnw CRLF-es lehet
RUN sed -i 's/\r$//' mvnw && chmod +x mvnw && ./mvnw -q -B dependency:go-offline
COPY src src
RUN ./mvnw -q -B -DskipTests package && cp target/*.jar /app.jar

FROM eclipse-temurin:25-jre
# A documents-dir / voice-dir relatív (data/...): a working directory /app, a data/ kötetként jön
WORKDIR /app
COPY --from=build /app.jar /opt/mediai/app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/opt/mediai/app.jar"]
