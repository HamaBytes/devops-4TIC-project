# SonarQube Report — Project `devops-4tic-project` (Quality Gate & measures)

SonarQube local server analysed the Spring Boot backend of this
repository (Atelier 6). Measures below were re-read from the SonarQube
API on 08/12/2026. Captures are in `../preuves/sonarqube/` (PNG + text).
Detailed setup steps: `../atelier6-sonarqube.md`.

## 1. Server & project

| Item | Value |
|---|---|
| Server | SonarQube **9.9.8.100196**, status `UP` (`GET /api/system/status`) |
| Deployment | Docker container `sonarqube` (`sonarqube:lts-community`, `docker-compose.yml`), port **9000** |
| URL | http://localhost:9000 (login `admin` / `sonar`) |
| Project key | `devops-4tic-project` |
| Project name | `DevOps-AppGestionDesProjets` |
| Dashboard | http://localhost:9000/dashboard?id=devops-4tic-project |
| Analyses | 1 analysis — 07/12/2026 21:32 CET (`ANALYSIS SUCCESSFUL`) |

## 2. Quality Gate result

```
$ GET /api/qualitygates/project_status?projectKey=devops-4tic-project
{"projectStatus":{"status":"OK","caycStatus":"compliant"}}
```

**Quality Gate: PASSED (OK, compliant)** — the pipeline stage
`Quality Gate` (`waitForQualityGate()`, 5-minute timeout) therefore
lets the build continue.

### Capture 1 — Quality Gate + measures (API)

![SonarQube quality gate and measures](../preuves/sonarqube/01-quality-gate-measures.png)

## 3. Measures (project overview)

| Measure | Value |
|---|---|
| Lines of code (ncloc) | 636 |
| Bugs | **3** |
| Vulnerabilities | **0** |
| Code smells | **1** |
| Coverage (JaCoCo) | **1.4 %** |
| Duplicated lines | 0.0 % |
| Technical debt | 10 min |
| Reliability rating | C (3.0) — due to the MAJOR bugs below |
| Security rating | A (1.0) |
| Tests | 1 (context-load test — explains the 1.4 % coverage) |

Coverage path: the `pom.xml` configures JaCoCo (0.8.12) to generate
`target/site/jacoco/jacoco.xml`, referenced by
`sonar.coverage.jacoco.xmlReportPaths`. With a single
`contextLoads` test, coverage is naturally very low (1.4 %).

## 4. Issues detail (4 open issues)

### Capture 2 — issues list (API)

![SonarQube issues](../preuves/sonarqube/02-issues.png)

| Severity | Type | Rule | Location | Message |
|---|---|---|---|---|
| MAJOR | BUG | java:S2259 | `EquipeServiceImpl.java:57` | A NullPointerException could be thrown; "equipe" is nullable here |
| MAJOR | BUG | java:S2259 | `EquipeServiceImpl.java:65` | A NullPointerException could be thrown; "equipe" is nullable here |
| MAJOR | BUG | java:S2259 | `ProjetDetailleServiceImpl.java:54` | A NullPointerException could be thrown; "projetDetaille" is nullable here |
| BLOCKER | CODE_SMELL | java:S2699 | `BackendApplicationTests.java:10` | Add at least one assertion to this test case |

These 4 violations are **kept voluntarily** for this analysis
(equivalent to the "bonus" part of the workshop PDF): the Quality Gate
still passes because its conditions are met, and fixing the bugs will
be a separate commit followed by a new analysis.

## 5. Jenkins ↔ SonarQube integration

Already in place (see `../atelier6-sonarqube.md`):

- `pom.xml`: `sonar.projectKey=devops-4tic-project`,
  `sonar.projectName=DevOps-AppGestionDesProjets`,
  `sonar.host.url=http://localhost:9000`, JaCoCo XML path,
  `sonar-maven-plugin` 4.0.0.4121 (compatible with SonarQube 9.9).
  **The token is never written in the pom.**
- `Jenkinsfile`: `withSonarQubeEnv('SonarQube')` injects
  `SONAR_HOST_URL` / `SONAR_AUTH_TOKEN`; the analysis runs
  `mvn sonar:sonar -Dsonar.host.url=$SONAR_HOST_URL -Dsonar.login=$SONAR_AUTH_TOKEN -Dsonar.token=$SONAR_AUTH_TOKEN`
  (`sonar.login` required by scanner 4.0 / SonarQube 9.9).
- Webhook on the SonarQube project →
  `http://host.docker.internal:8080/sonarqube-webhook/` so that
  `waitForQualityGate()` returns in Jenkins.
- Plugin **SonarQube** installed in Jenkins ✅ and server "SonarQube"
  declared ✅ (injection visible in build #7 log). Build #7 (08/12)
  failed at the analysis with `Not authorized`: the token stored in
  the Jenkins credential is invalid (the pre-existing admin token
  `jenkins-pipeline-1796675450` was only ever used for the local
  validation). A fresh token `jenkins-pipeline-20261208` was generated
  via the API on 08/12 and validated (scanner-style auth → `admin`);
  it only remains to paste it into the Jenkins credential and re-run
  the build (see `RAPPORT_JENKINS.md` §5).

## 6. Screenshots (SonarQube UI)

Captured on 08/12/2026 from http://localhost:9000 (SonarQube Community
9.9.8), project `DevOps-AppGestionDesProjets` (`devops-4tic-project`),
analysis of 07/12/2026 21:32.

### Project dashboard

![SonarQube dashboard](../preuves/sonarqube/03-sonar-dashboard.png)

*Quality Gate **Passed**. Overall code: Bugs 3 (Reliability C),
Vulnerabilities 0 (A), Security Hotspots 4 (0 % reviewed), Code Smells 1
(A, 10 min debt), Coverage 1.4 % on 70 lines, Duplications 0.0 % on 636
lines.*

### Issues

![SonarQube issues](../preuves/sonarqube/04-sonar-issues.png)

*4 open issues (40 min effort): 3 Major bugs "NullPointerException could
be thrown" (`EquipeServiceImpl` L57 and L65, `ProjetDetailleServiceImpl`
L54) and 1 Blocker code smell "Add at least one assertion to this test
case" (`BackendApplicationTests` L10).*

### Quality Gate definition

![SonarQube quality gate](../preuves/sonarqube/05-sonar-qualitygate.png)

*Default gate "Sonar way". Conditions on new code: coverage ≥ 80 %,
duplicated lines ≤ 3 %, maintainability/reliability/security ratings A,
security hotspots reviewed 100 %. The project passes because these
conditions apply to new code only.*
