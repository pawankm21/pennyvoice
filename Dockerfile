# PennyVoice production image: React PWA bundled into the Spring Boot jar,
# so frontend + /api share one origin (required by the SameSite=Strict
# refresh cookie and CSRF flow).

# ---- Stage 1: frontend ----
FROM node:22-alpine AS frontend
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY . .
RUN npm run build

# ---- Stage 2: backend jar (bundles ../dist as static resources) ----
FROM eclipse-temurin:21-jdk-alpine AS backend
WORKDIR /build
COPY backend ./backend
COPY --from=frontend /app/dist ./dist
# Tests are skipped in the image build: backend tests use Testcontainers,
# which needs a Docker daemon. Run `./backend/mvnw verify` in CI instead.
RUN cd backend && ./mvnw -q -DskipTests package

# ---- Stage 3: runtime ----
FROM eclipse-temurin:21-jre-alpine
RUN addgroup -S pennyvoice && adduser -S pennyvoice -G pennyvoice
WORKDIR /app
COPY --from=backend /build/backend/target/pennyvoice-0.0.1-SNAPSHOT.jar app.jar
USER pennyvoice
ENV PORT=8080 \
    SERVER_ADDRESS=0.0.0.0 \
    COOKIE_SECURE=true \
    JAVA_OPTS="-XX:MaxRAMPercentage=65.0"
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1
ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar app.jar"]
