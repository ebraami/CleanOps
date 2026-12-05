# CleanOps - Spring Boot backend image (Maven, Java 17).
# TEMPLATE: adjust only if the backend's build or Java version changes.
# Build context = the backend/ folder (the one that contains pom.xml).

# ---------- build stage ----------
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /workspace

# download dependencies first so this layer is cached until pom.xml changes
COPY pom.xml .
RUN mvn -B -q -DskipTests dependency:go-offline

COPY src ./src
# tests run in CI / locally, not while building the image
RUN mvn -B -q -DskipTests package

# ---------- runtime stage ----------
FROM eclipse-temurin:17-jre
WORKDIR /app

RUN groupadd --system spring && useradd --system --gid spring --uid 1001 spring
COPY --from=build /workspace/target/*.jar /app/app.jar
USER spring

ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
