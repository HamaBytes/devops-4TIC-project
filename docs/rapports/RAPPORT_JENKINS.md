# Jenkins Report — Pipeline "Devops pipeline" (build history & current pipeline)

Local Jenkins (http://localhost:8080, systemd service) running the
Pipeline-from-SCM job for this repository. Data below is taken from the
job's own on-disk build records (`/var/lib/jenkins/jobs/Devops pipeline/`)
on 08/12/2026 — the same information as the Jenkins UI build history.
Captures are in `../preuves/jenkins/` (PNG + text).

## 1. Job configuration

| Item | Value |
|---|---|
| Job name | `Devops pipeline` |
| Type | Pipeline (`CpsScmFlowDefinition`) |
| SCM | GitHub — `https://github.com/HamaBytes/devops-4TIC-project` |
| Branch | `*/home` |
| Script path | `Jenkinsfile` (repository root) |
| Agent | Jenkins built-in node (workspace `/var/lib/jenkins/workspace/Devops pipeline`) |
| Builds so far | #1–#7 (`nextBuildNumber` = 8) |

## 2. Build history (#1–#6, 07/12/2026 evening)

### Capture 1 — builds history

![Jenkins builds history](../preuves/jenkins/01-builds-history.png)

| Build | Started (CET) | Result | Duration | Cause / notes |
|---|---|---|---|---|
| #1 | 07/12 20:17:05 | FAILURE | 15.7 s | `Unable to find Jenkinsfile from git …` (script not at the expected path yet) |
| #2 | 07/12 20:17:29 | FAILURE | 1.9 s | `Unable to find Jenkinsfile from git …` |
| #3 | 07/12 20:19:30 | FAILURE | 0.9 s | `Unable to find DevOps-AppGestionDesProjets/backend/jenkinsfile from git …` (old script path) |
| #4 | 07/12 20:21:28 | FAILURE | 0.7 s | Same wrong script path as #3 |
| #5 | 07/12 20:50:20 | FAILURE | 2.7 s | `Unable to find Jenkinsfile from git …` (Jenkinsfile not yet pushed on the `home` branch at that moment) |
| #6 | 07/12 20:52:28 | **SUCCESS** | 159.6 s (2m40s) | First complete run — see §3 |
| #7 | 08/12 10:29:55 | FAILURE | 105.1 s | First run of the current pipeline: Backend Tests ✅, SonarQube Analysis ❌ `Not authorized` (invalid token in Jenkins), downstream stages skipped — see §5 |

Reading: builds #1–#5 are all "Jenkinsfile not found" configuration
errors (script-path/branch problems), fixed between attempts. They are
the classic Pipeline-from-SCM pitfalls: the script path must match the
file's real location in the repository (`Jenkinsfile` at root) and the
file must exist on the configured branch (`home`).

Build #7 (08/12/2026 10:29, FAILURE, 105 s) was the first run of the
current 8-stage pipeline: `Backend Tests` passed (1 test, JaCoCo
report), the SonarQube server configuration was injected correctly,
but `SonarQube Analysis` failed with `Not authorized` (invalid token
stored in Jenkins), so Quality Gate / Package / Frontend / Docker
stages were skipped. Capture: `../preuves/jenkins/03-build7-failure.png`.

## 3. Build #6 — first successful run (detail)

Started 07/12/2026 20:52:28 by user `mohammed chahbani`, duration
2m40s, `Finished: SUCCESS`.

### Capture 2 — build #6 console (stages)

![Jenkins build 6 console](../preuves/jenkins/02-build6-console.png)

Stages executed (that run used the Jenkinsfile version then on GitHub):

1. `Declarative: Checkout SCM` / `Checkout` — `Obtained Jenkinsfile from git …`
2. `Backend Build & Test` — `./mvnw -B clean test` →
   `Tests run: 1, Failures: 0, Errors: 0` → `BUILD SUCCESS`
3. `Frontend Build` — npm available path
4. `Declarative: Post Actions` —
   `SUCCESS: backend built and tested (frontend built if Node.js was available).`

> Note: build #6 predates the SonarQube and Docker stages (added to the
> Jenkinsfile afterwards, commits `15c5972` and `bde1a0d`). It proves the
> SCM checkout + backend/frontend build path; the newer stages are
> validated by the following build (#7 attempted 08/12, blocked at the
> SonarQube token — see §2/§5).

## 4. Current pipeline (in the repository)

The root `Jenkinsfile` now defines 8 stages:

```
Checkout → Backend Tests (clean test jacoco:report)
         → SonarQube Analysis (withSonarQubeEnv + mvn sonar:sonar)
         → Quality Gate (waitForQualityGate, 5 min timeout, abort if not OK)
         → Package (mvn package -DskipTests + archive jar)
         → Frontend Build (npm if available)
         → Docker Build (docker build devops-backend:latest / :$BUILD_NUMBER)
         → Docker Push (login --password-stdin, tag + push hamabytes/devops-backend)
```

This version is committed and pushed on `origin/home`
(`5057226` = `origin/home`), so the next Jenkins build will pick it up.

## 5. Status of prerequisites & next build

| Prerequisite | Status |
|---|---|
| Job SCM (GitHub, branch `*/home`, script `Jenkinsfile`) | ✅ configured (builds #1–#6 prove it) |
| Current Jenkinsfile (Sonar + Docker stages) on `home` | ✅ pushed (`5057226`) |
| SonarQube plugin in Jenkins | ✅ installed (`sonar.jpi`) |
| SonarQube server declared in Jenkins (name `SonarQube`, URL `http://localhost:9000`) | ✅ declared — build #7 log: `Injection des variables d'environnement SonarQube en utilisant la configuration: SonarQube`. ⚠️ **Token invalid**: build #7 failed at `SonarQube Analysis` with `Not authorized`. The only pre-existing admin token (`jenkins-pipeline-1796675450`, created 07/12) shows a single use (local validation) — the value stored in the Jenkins credential differs. **Fix (done 08/12)**: a fresh token `jenkins-pipeline-20261208` was generated via the SonarQube API and validated (scanner-style Basic auth → login `admin`); it is stored locally in `/tmp/opencode/sonar-jenkins-token-new.txt`. Remaining manual step: paste its content into the Jenkins credential used by the SonarQube server (*Manage Jenkins → Credentials → … → Update*, no trailing spaces), then re-run the build. |
| Webhook SonarQube → Jenkins (`http://host.docker.internal:8080/sonarqube-webhook/`) | ✅ created on the SonarQube project (needed for `waitForQualityGate()`) |
| Credential `dockerhub-credentials` (username + Docker Hub access token) | ✅ created (per project notes) — will be exercised by the `Docker Push` stage |

**Next step:** declare the SonarQube server (above), then *Build Now* on
job `Devops pipeline` → build #7 runs the full pipeline:
tests + JaCoCo → SonarQube analysis → Quality Gate → package →
frontend → Docker build → Docker push to
`hamabytes/devops-backend`.

## 6. Screenshots (Jenkins UI)

Captured on 08/12/2026 from http://localhost:8080, job `Devops pipeline`.

### Build history

![Jenkins UI build history](../preuves/jenkins/03-jenkins-ui-history.png)

*Builds #1–#7: #6 is the last successful/stable build. #7 (08/12, 10:29)
ran the extended pipeline: Backend Tests passed, then SonarQube Analysis
failed with `Not authorized. Please check the properties sonar.login and
sonar.password.` (SonarQube token not configured in Jenkins, see §5), so
Quality Gate and the following stages were skipped.*

### Build #6 — stage view

![Jenkins UI build 6 stages](../preuves/jenkins/04-jenkins-ui-build.png)

*All stages green: Checkout SCM, Checkout, Backend Build & Test (2 min 32 s),
Frontend Build, Post Actions. Total 2 min 39 s.*
