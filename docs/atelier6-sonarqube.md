# Atelier 6 — Intégration SonarQube dans le pipeline Jenkins

## Ce qui a été fait automatiquement

- **SonarQube** (Partie 1) : conteneur `sonarqube` déjà lancé via
  `docker compose` (`sonarqube:lts-community`, port **9000**, vérifié
  `UP` via `/api/system/status`, version serveur **9.9.8.100196**).
  Mot de passe admin changé : `admin` / **`sonar`** (exemple du PDF),
  via l'API SonarQube.
  `extra_hosts: host.docker.internal:host-gateway` ajouté au service
  pour que le webhook SonarQube → Jenkins atteigne l'hôte.
- **Projet SonarQube** (Partie 2) : créé via API —
  Project Key **`devops-4tic-project`**, Display Name
  **`DevOps-AppGestionDesProjets`** (visible sur
  http://localhost:9000/dashboard?id=devops-4tic-project).
  Token Jenkins généré par API et enregistré **localement** dans
  `/tmp/opencode/sonar-jenkins-token.txt` (contenu jamais commité) :
  à recopier dans le credential Jenkins (voir ci-dessous).
- **Webhook** : créé sur le projet, URL
  `http://host.docker.internal:8080/sonarqube-webhook/`
  (indispensable pour que `waitForQualityGate()` revienne).
- **`pom.xml`** (Partie 4) : propriétés `sonar.projectKey`,
  `sonar.projectName`, `sonar.host.url`, couverture JaCoCo
  (`sonar.coverage.jacoco.xmlReportPaths`), plugin JaCoCo 0.8.12 et
  plugin `sonar-maven-plugin` 4.0.0.4121 (compatible SonarQube 9.9).
  ⚠️ Le token n'est **pas** écrit dans le pom (l'exemple du PDF met
  `sonar.login` en clair — à éviter) : Jenkins l'injecte.
- **`Jenkinsfile`** (Partie 4) : stages
  `Checkout → Backend Tests (clean test jacoco:report) →
  SonarQube Analysis (withSonarQubeEnv + mvn sonar:sonar) →
  Quality Gate (waitForQualityGate, timeout 5 min, échec = abort) →
  Package (mvn package -DskipTests + archive du jar) →
  Frontend Build (npm si disponible)`.
  Note SonarQube 9.9 / scanner 4.0 : le token doit être passé en
  `sonar.login` (le pipeline passe `sonar.login` **et** `sonar.token`).
- **Analyse de validation exécutée** (mêmes commandes que le pipeline) :
  `ANALYSIS SUCCESSFUL`, tests verts, rapport JaCoCo généré.

## Reste à faire dans l'interface Jenkins (Partie 3)

1. **Installer le plugin** : *Administrer Jenkins → Plugins →
   Available* → **SonarQube** → *Install* (absent actuellement ; un
   redémarrage peut être demandé).
2. *Administrer Jenkins → Configurer le système → SonarQube servers* :
   cocher *Enable injection of SonarQube server configuration as build
   environment variables* (déjà fait implicitement par
   `withSonarQubeEnv`), ajouter un serveur :
   - **Name** : `SonarQube` (exactement, utilisé par le pipeline)
   - **Server URL** : `http://localhost:9000`
     (l'IP du PDF est un exemple propre à leur VM)
   - **Server authentication token** : *Add → Secret text*, coller le
     contenu de `/tmp/opencode/sonar-jenkins-token.txt`
     (`cat /tmp/opencode/sonar-jenkins-token.txt`), nommer le
     credential `sonar-token` par exemple.
3. *Tools → SonarQube Scanner* : installation **inutile pour ce
   pipeline** (analyse via le plugin Maven `sonar:sonar`) — ne pas
   confondre avec l'étape 1 ci-dessus (le plugin Jenkins, lui, est
   obligatoire).
4. **Lancer un build** du job « Devops pipeline » (Script Path :
   `Jenkinsfile`, branche `*/home`) et vérifier que les stages
   SonarQube / Quality Gate / Package passent.

## Partie 5 — Résultats de l'analyse (mesurés via l'API SonarQube)

Projet `devops-4tic-project`, après l'analyse de validation :

| # | Question | Réponse mesurée |
|---|----------|-----------------|
| 1 | Statut du Quality Gate | **OK (Passed)** — `project_status.status = OK`, `caycStatus = compliant` |
| 2 | Bugs | **3** |
| 3 | Vulnérabilités | **0** |
| 4 | Code Smells | **1** |
| 5 | Coverage | **1.4 %** (1 seul test : chargement du contexte) |
| 6 | Duplications | **0.0 %** (0 ligne dupliquée) |
| 7 | Dette technique | **10 minutes** (rating A) |

Issues détaillées (4 violations au total) :

- **BUG MAJOR** `java:S2259` — « A NullPointerException could be thrown » :
  `EquipeServiceImpl.java:57`, `EquipeServiceImpl.java:65`,
  `ProjetDetailleServiceImpl.java:54` (entité nullable déréférencée).
- **CODE_SMELL BLOCKER** `java:S2699` —
  `BackendApplicationTests.java:10` : test sans assertion.

Ces bugs sont **conservés volontairement** pour cette analyse
(équivalent « bonus » du PDF) ; leur correction fera l'objet d'un
commit séparé avec une nouvelle analyse.

## Captures d'écran à fournir (correspondance)

1. Dashboard SonarQube : http://localhost:9000 (login `admin` / `sonar`)
2. Projet créé : http://localhost:9000/dashboard?id=devops-4tic-project
3. Configuration SonarQube dans Jenkins : à capturer après l'étape
   « Reste à faire » ci-dessus (Administrer Jenkins → Configurer le système)
4. Pipeline Jenkins, stages verts : après le build suivant la config Jenkins
5. Dashboard après analyse : même URL que (2) — Bugs 3, Vulnérabilités 0, Code Smells 1
6. Quality Gate : **Passed** (visible sur le dashboard du projet)
