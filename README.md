# devops-4TIC-project

DevOps stack (SonarQube, Prometheus, Alertmanager, Grafana) plus the
application under `DevOps-AppGestionDesProjets/` (Spring Boot backend +
Angular frontend), tracked as regular files in this repository.

## Structure

```
Jenkinsfile                        # canonical CI pipeline (repo root)
docker-compose.yml                 # SonarQube / Prometheus / Alertmanager / Grafana
.env.example                       # env-var template (copy values, never commit secrets)
prometheus/  alertmanager/         # monitoring configuration
scripts/check-tools.sh             # local Git/Java/Maven check (requires Java >= 17)
DevOps-AppGestionDesProjets/
├── backend/                       # Spring Boot (pom.xml, mvnw, src/)
└── frontend/                      # Angular (package.json, src/)
```

## Backend (Spring Boot)

Prerequisites: Java 17+, and a MySQL reachable at `SPRING_DATASOURCE_URL`
(default `jdbc:mysql://localhost:3306/test_db`, user/password/key overridable —
see `.env.example`).

```bash
cd DevOps-AppGestionDesProjets/backend
./mvnw clean test                  # tests use in-memory H2, no MySQL needed
./mvnw spring-boot:run             # http://localhost:8080 (SERVER_PORT)
```

Metrics: with Actuator + Prometheus registry on the classpath,
`GET http://localhost:8080/actuator/prometheus` is scraped by Prometheus
(`host.docker.internal:8080` in `prometheus/prometheus.yml`).

## Frontend (Angular)

```bash
cd DevOps-AppGestionDesProjets/frontend
npm ci
npm start                          # http://localhost:4200, API at http://localhost:8080
npm run build
```

## CI / monitoring

- **Jenkins:** configure the job to use the root `Jenkinsfile` from SCM
  (script path `Jenkinsfile`). Stages: backend tests (+ JaCoCo report),
  SonarQube analysis (`mvn sonar:sonar`, token injected by Jenkins —
  see `docs/atelier6-sonarqube.md`), Quality Gate check, packaging of
  the backend jar, and frontend build when `npm` is available.
- **Tools stack:** `docker compose up` starts SonarQube (:9000),
  Prometheus (:9090), Alertmanager (:9093) and Grafana (:3000,
  password via `GRAFANA_ADMIN_PASSWORD`, see `.env.example`).
  Prometheus also scrapes the Spring Boot app running on the host at :8080.
