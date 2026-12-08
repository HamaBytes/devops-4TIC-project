# Atelier Docker — Image Spring Boot, MySQL, Docker Hub et pipeline Jenkins

Stack réalisée et vérifiée sur la machine de développement le **07/12/2026** :
un backend Spring Boot packagé dans une image construite depuis un
`Dockerfile`, une base MySQL dans un second conteneur, les deux conteneurs
lancés ensemble (Docker Compose) et testés en CRUD de bout en bout, l'image
taguée/poussée vers Docker Hub, et les stages de build/push intégrés au
pipeline Jenkins du dépôt.

Les captures ci-dessous sont les **sorties réelles des commandes**,
régénérées en images PNG. Les fichiers texte correspondants sont conservés
dans `../preuves/docker/` à côté des PNG.

---

## 1. Environnement

| Outil | Version constatée |
|---|---|
| Docker | 29.10.1 |
| Docker Compose | v5.8.1 |
| Java (hôte, pour `./mvnw`) | 21 (l'image utilise Java 17, `java.version=17` du `pom.xml`) |
| Spring Boot | 4.1.0 (`backend-1.0.0.jar`) |
| Driver MySQL | mysql-connector-j 9.7.0 |
| Jenkins (local, service systemd) | port hôte **8080** |
| SonarQube / Prometheus / Grafana | voir `docker-compose.yml` (stack outils, inchangée) |

## 2. Dockerfile du backend (livrable Spring)

`DevOps-AppGestionDesProjets/backend/Dockerfile` — build **multi-stage** :

```dockerfile
# Stage 1: Build Spring Boot application
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /app
COPY pom.xml .
COPY src ./src
RUN mvn -B clean package -DskipTests

# Stage 2: Production runtime
FROM eclipse-temurin:17-jre
WORKDIR /app
COPY --from=build /app/target/backend-1.0.0.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
```

- Stage 1 : l'image Maven compile le projet et produit le jar exécutable
  (`mvn package`). L'image finale ne contient ni Maven, ni les sources.
- Stage 2 : image JRE 17 « runtime » qui copie uniquement le jar du stage 1.
- `.dockerignore` (dans `backend/`) exclut `target/`, `.git/`, `.idea/`…
  du contexte de build envoyé au démon Docker.

### Build de l'image

```bash
docker build -t devops-backend:1.0 -t devops-backend:latest \
  DevOps-AppGestionDesProjets/backend
```

Résultat vérifié : image `devops-backend:1.0` / `:latest` de **536 MB**
(build Maven interne : ~2 min 25 la première fois).

## 3. Image MySQL compatible

```bash
docker pull mysql:8.4
```

Choix justifié par la compatibilité avec le driver embarqué
(mysql-connector-j 9.7, Spring Boot 4.1) : MySQL 8.4 LTS, authentification
`caching_sha2_password` — d'où le paramètre JDBC
`allowPublicKeyRetrieval=true` ajouté dans le `docker-compose.app.yml`
(sans lui, le back échoue au démarrage avec
`Public Key Retrieval is not allowed`, voir §8).

## 4. Lancement des deux conteneurs

Nouveau fichier **`docker-compose.app.yml`** (séparé de la stack outils) :

| Service | Image | Rôle | Port hôte → conteneur |
|---|---|---|---|
| `mysql` (`devops-mysql`) | `mysql:8.4` | Base `test_db`, volume `mysql_data` persistant, healthcheck `mysqladmin ping` | **3307** → 3306 |
| `backend` (`devops-backend`) | `devops-backend:1.0` (construite) | API Spring Boot, démarre quand MySQL est `healthy` (`depends_on: condition: service_healthy`) | **8081** → 8080 |

Le backend se connecte à `jdbc:mysql://mysql:3306/test_db`, où
`mysql` est le nom du service : le DNS interne de Docker Compose le résout
vers l'IP du conteneur MySQL (`172.20.0.2` ; backend `172.20.0.3`, vérifié
par `docker inspect` et `docker network inspect devops-app_default`).
Les tables sont créées/mises à jour par Hibernate (`ddl-auto=update`).

**Pourquoi 3307/8081 côté hôte ?** Sur cette machine, le 3306 est déjà pris
par un MySQL local et le 8080 par le Jenkins local. Les ports hôtes sont
donc paramétrés (`MYSQL_HOST_PORT` / `BACKEND_HOST_PORT`, défauts
3307/8081) ; la communication **inter-conteneurs reste en 3306/8080**.

```bash
docker compose -f docker-compose.app.yml up -d --build
```

### Capture 1 — serveurs opérationnels (`docker ps`)

![docker ps](../preuves/docker/01-docker-ps.png)

Les deux conteneurs sont `Up` : `devops-backend` (`devops-backend:1.0`)
et `devops-mysql` (`mysql:8.4`, `(healthy)`).

## 5. Vérification CRUD back ↔ MySQL

Healthcheck applicatif d'abord :

```bash
$ curl -s http://localhost:8081/actuator/health
{"groups":["liveness","readiness"],"status":"UP"}
```

Puis un cycle CRUD complet sur les API REST (`/entreprise`, `/projet`,
`/equipe`) : création, lecture, mise à jour, assignations
(équipe ↔ entreprise / projet), suppression.

### Capture 2 — test CRUD via l'API

![CRUD API](../preuves/docker/03-crud-api.png)

Points vérifiés : `POST /entreprise/add`, `POST /projet/add`,
`POST /equipe/add`, `PUT /equipe/assign-entreprise/1/1`,
`PUT /equipe/assign-projet/1/1`, `PUT /entreprise/update`,
`GET /entreprise/all`, `GET /equipe/all`, `GET /projet/all`,
`DELETE /entreprise/delete/2` (création puis suppression d'une entreprise
temporaire, confirmée absente au `GET` suivant).

## 6. Inspection dans le conteneur MySQL

```bash
docker exec -e MYSQL_PWD=root devops-mysql mysql -uroot test_db \
  -e "SHOW TABLES; SELECT * FROM entreprises; ..."
```

### Capture 3 — tables et données dans MySQL

![MySQL tables](../preuves/docker/02-mysql-tables.png)

Les 5 tables créées par Hibernate (`entreprises`, `equipes`,
`equipes_projets`, `projets`, `projets_detailles`) existent, et les lignes
créées via l'API (étape 5) y sont bien présentes — y compris la clé
étrangère `equipes.entreprise_id = 1` issue de l'assignation. C'est la
preuve que le back (conteneur `devops-backend`) écrit bien dans la base du
conteneur MySQL (`devops-mysql`), via le réseau Compose.

### Capture 4 — images présentes localement

![docker images](../preuves/docker/04-docker-images.png)

## 7. Push de l'image sur Docker Hub

Compte Docker Hub **`hamabytes`** créé, connexion CLI puis tag/push
depuis la machine (mot de passe/token saisi localement, jamais dans le
chat ni dans les logs) :

```bash
docker login -u hamabytes
docker tag devops-backend:1.0 hamabytes/devops-backend:1.0
docker tag devops-backend:1.0 hamabytes/devops-backend:latest
docker push hamabytes/devops-backend:1.0
docker push hamabytes/devops-backend:latest
```

> ✅ **Push effectué le 07/12/2026 à 21:51 (CET)** : dépôt public
> [`hamabytes/devops-backend`](https://hub.docker.com/r/hamabytes/devops-backend),
> tags `1.0` et `latest`, digest commun
> `sha256:4f1a519c7165…c3e16` (manifest 856 o, image ~161 MB compressée),
> revérifié via l'API Docker Hub le 08/12/2026.
>
> ### Capture 5 — push de l'image sur Docker Hub
>
> ![docker push Docker Hub](../preuves/docker/05-dockerhub-push.png)
>
> ### Capture 6 — dépôt sur Docker Hub (onglet Tags)
>
> ![Docker Hub](../preuves/docker/05-dockerhub-compte.png)
>
> *Page Docker Hub (capturée le 08/12/2026) : dépôt
> `hamabytes/devops-backend`, tags `1.0` et `latest`, même digest
> linux/amd64 `315908c424df` (le digest `4f1a519c…` ci-dessus est celui
> de l'index multi-plateforme), 153.76 MB compressés.*

## 8. Intégration dans le pipeline Jenkins

Le `Jenkinsfile` racine (qui contient déjà l'atelier SonarQube) a été
étendu de deux stages, sans modifier les stages existants
(`Checkout → Backend Tests → SonarQube Analysis → Quality Gate →
Package → Frontend Build →` **`Docker Build` → `Docker Push`**). Vérifié
par `git diff` : l'ajout est purement additif.

- **`Docker Build`** : `docker build -t devops-backend:latest
  -t devops-backend:$BUILD_NUMBER DevOps-AppGestionDesProjets/backend`
  (si `docker` est absent de l'agent, warning + skip, comme pour npm).
- **`Docker Push`** : lit le credential Jenkins **`dockerhub-credentials`**
  (type *Username with password*, mot de passe = **access token** Docker
  Hub), se connecte via `docker login --password-stdin`, retague en
  `<username>/devops-backend:latest` et `:<BUILD_NUMBER>`, puis `push`.

À configurer une fois dans Jenkins (`http://localhost:8080`) :

1. *Manage Jenkins → Credentials → System → Global credentials →
   Add credentials* : *Username with password*, ID
   **`dockerhub-credentials`**, username = compte Docker Hub,
   password = token créé sur hub.docker.com (*Account Settings →
   Personal access tokens*).
2. Job pipeline existant : *Pipeline script from SCM*, Script Path
   `Jenkinsfile` (le job doit déjà pointer sur ce dépôt/branche).
3. *Build Now* : les stages Docker s'exécutent après `Package`/
   `Frontend Build`.

> ⚠️ Le push **via Jenkins** n'a **pas** encore été exécuté : le credential
> `dockerhub-credentials` est bien créé dans Jenkins (vérifié), mais le
> premier build avec les stages Docker a été tenté le 08/12 (build #7) :
> le serveur SonarQube est bien déclaré dans Jenkins, mais l'analyse a
> échoué (`Not authorized`, token Jenkins invalide — un nouveau token a
> été généré le 08/12, reste à le coller dans le credential Jenkins puis
> relancer le build ; cf. `RAPPORT_JENKINS.md` §5).
> Le push manuel (§7) est déjà effectué ; le premier build Jenkins
> validera les stages `Docker Build`/`Docker Push` de bout en bout.

## 9. Commandes Docker manipulées dans l'atelier

```bash
docker --version / docker compose version
docker pull mysql:8.4
docker build -t devops-backend:1.0 <backend>
docker images
docker ps / docker compose -f docker-compose.app.yml ps
docker compose up -d --build / down        # (-v : reset du volume MySQL)
docker logs devops-backend
docker exec devops-mysql mysql -uroot test_db -e "SHOW TABLES; ..."
docker inspect devops-backend / devops-mysql
docker network inspect devops-app_default
docker volume ls
docker tag <image> <dockerhub-username>/devops-backend:1.0
docker push <dockerhub-username>/devops-backend:1.0   # §7
docker login
```

## 10. Problèmes rencontrés et solutions

1. **Port hôte 3306 déjà utilisé** (`address already in use`) au premier
   `docker compose up` → port hôte MySQL décalé à **3307**
   (`MYSQL_HOST_PORT`). Le 8080 étant pris par Jenkins, le back est exposé
   en **8081** (`BACKEND_HOST_PORT`). Aucun processus local n'a été arrêté.
2. **`Public Key Retrieval is not allowed`** au démarrage du back
   (MySQL 8.4, `caching_sha2_password`, connexion non-TLS) → ajout de
   `allowPublicKeyRetrieval=true` (+ `useSSL=false`, `serverTimezone=UTC`)
   dans `SPRING_DATASOURCE_URL`. Après correction : `Started
   BackendApplication`, `/actuator/health` = `UP`.
3. **Warning « orphan containers »** Compose (le projet par défaut
   `devops-stack` mélangeait stack outils et stack app) → nom de projet
   dédié `name: devops-app` dans `docker-compose.app.yml`.

## 11. Fichiers livrés

| Fichier | Contenu |
|---|---|
| `DevOps-AppGestionDesProjets/backend/Dockerfile` | Image du back (multi-stage Maven → JRE 17) |
| `docker-compose.app.yml` | Services `backend` + `mysql` (healthcheck, volume, réseau) |
| `../preuves/docker/` | Captures PNG + `.txt` : `docker ps`, tables MySQL, CRUD, images, push Docker Hub, page du dépôt Docker Hub |
| `Jenkinsfile` | Stages `Docker Build` / `Docker Push` ajoutés au pipeline (credential `dockerhub-credentials`) |
| `README.md`, `.env.example` | Sections/commandes de l'atelier documentées |
| `RAPPORT_ATELIER_DOCKER.md` | Ce rapport |

Arrêt de la stack app :

```bash
docker compose -f docker-compose.app.yml down      # -v pour effacer aussi la base
```
