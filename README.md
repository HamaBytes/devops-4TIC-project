# devops-4TIC-project

DevOps stack (SonarQube, Prometheus, Alertmanager, Grafana) plus the
application under `DevOps-AppGestionDesProjets/` (Spring Boot backend +
Angular frontend), tracked as regular files in this repository.

## Structure

```
Jenkinsfile                        # canonical CI pipeline (tests, SonarQube, package, Docker build/push)
docker-compose.yml                 # SonarQube / Prometheus / Alertmanager / Grafana
docker-compose.app.yml             # Atelier Docker: Spring backend (Dockerfile) + MySQL 8.4
.env.example                       # env-var template (copy values, never commit secrets)
DevOps-AppGestionDesProjets/
├── backend/                       # Spring Boot (pom.xml, mvnw, src/, Dockerfile)
└── frontend/                      # Angular (package.json, src/)
k8s/                               # Kind cluster config + MySQL / backend manifests (WIP)
prometheus/  alertmanager/         # monitoring configuration
scripts/                           # check-tools.sh, k8s-up.sh, k8s-down.sh
docs/
├── atelier6-sonarqube.md          # SonarQube + Jenkins setup steps
├── rapports/                      # atelier reports (Docker, Jenkins, SonarQube), .md + .pdf
└── preuves/{docker,jenkins,sonarqube}/   # PNG/text captures referenced by the reports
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

## Atelier Docker — backend Spring + MySQL

```bash
# 1. Build the backend image from its multi-stage Dockerfile
docker build -t devops-backend:1.0 DevOps-AppGestionDesProjets/backend

# 2. Pull a MySQL image compatible with mysql-connector-j (Spring Boot)
docker pull mysql:8.4

# 3. Launch both containers (backend waits for MySQL "healthy")
docker compose -f docker-compose.app.yml up -d --build
docker compose -f docker-compose.app.yml ps        # docker ps
curl http://localhost:8081/actuator/health         # {"status":"UP",...}
curl http://localhost:8081/entreprise/all          # CRUD API
docker exec -e MYSQL_PWD=root devops-mysql mysql -uroot test_db -e "SHOW TABLES;"

# 4. Push the backend image to Docker Hub (after `docker login`)
docker tag devops-backend:1.0 <dockerhub-username>/devops-backend:1.0
docker push <dockerhub-username>/devops-backend:1.0
```

Host ports default to **3307** (MySQL) and **8081** (backend) because 3306
(local MySQL) and 8080 (local Jenkins) are already taken on this machine —
override with `MYSQL_HOST_PORT` / `BACKEND_HOST_PORT`. Inter-container
traffic is unaffected: the backend reaches MySQL at `mysql:3306` on the
compose network. Full walkthrough, troubleshooting and screenshots:
[`docs/rapports/RAPPORT_ATELIER_DOCKER.md`](docs/rapports/RAPPORT_ATELIER_DOCKER.md).

## CI / monitoring

- **Jenkins:** configure the job to use the root `Jenkinsfile` from SCM
  (script path `Jenkinsfile`). Stages: backend tests (+ JaCoCo report),
  SonarQube analysis (`mvn sonar:sonar`, token injected by Jenkins —
  see `docs/atelier6-sonarqube.md`), Quality Gate check, packaging of
  the backend jar, frontend build when `npm` is available, then Docker
  image build and push to Docker Hub as `<username>/devops-backend`
  (credential `dockerhub-credentials` = Docker Hub access token; see
  `docs/rapports/RAPPORT_ATELIER_DOCKER.md`).
- **Tools stack:** `docker compose up` starts SonarQube (:9000),
  Prometheus (:9090), Alertmanager (:9093) and Grafana (:3000,
  password via `GRAFANA_ADMIN_PASSWORD`, see `.env.example`).
  Prometheus also scrapes the Spring Boot app running on the host at :8080.
