// Canonical pipeline for this repository (script path: Jenkinsfile).
// Jenkins must be configured to use this Jenkinsfile from SCM
// (Pipeline script from SCM -> script path: Jenkinsfile).
// Requirements on the agent:
//   - Git, Java 17+ (project java.version = 17)
//   - SonarQube plugin installed, with a server named "SonarQube"
//     configured in Manage Jenkins > Configure System (Atelier 6),
//     with the token stored as a Jenkins secret credential.
//   - A webhook in SonarQube (project or global) posting to
//     http://host.docker.internal:8080/sonarqube-webhook/
//     (or your Jenkins URL) so waitForQualityGate can return.
// Node.js/npm is optional: the frontend stage is skipped with a
// warning when npm is not available on the agent.
pipeline {
    agent any

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Backend Tests') {
            steps {
                dir('DevOps-AppGestionDesProjets/backend') {
                    // jacoco:report generates target/site/jacoco/jacoco.xml for SonarQube coverage
                    sh './mvnw -B clean test jacoco:report'
                }
            }
        }

        stage('SonarQube Analysis') {
            steps {
                // Injects SONAR_HOST_URL / SONAR_AUTH_TOKEN from the Jenkins
                // SonarQube server config; the token is never written in the pom.
                withSonarQubeEnv('SonarQube') {
                    dir('DevOps-AppGestionDesProjets/backend') {
                        // sonar.login is required by scanner 4.0 / SonarQube 9.9; sonar.token kept for newer servers
                        sh './mvnw -B sonar:sonar -Dsonar.host.url=$SONAR_HOST_URL -Dsonar.login=$SONAR_AUTH_TOKEN -Dsonar.token=$SONAR_AUTH_TOKEN'
                    }
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    script {
                        def qg = waitForQualityGate()
                        echo "SonarQube Quality Gate status: ${qg.status}"
                        if (qg.status != 'OK') {
                            error "Quality Gate failed with status: ${qg.status} (see SonarQube dashboard)"
                        }
                    }
                }
            }
        }

        stage('Package') {
            steps {
                dir('DevOps-AppGestionDesProjets/backend') {
                    sh './mvnw -B package -DskipTests'
                }
                archiveArtifacts artifacts: 'DevOps-AppGestionDesProjets/backend/target/*.jar', fingerprint: true
            }
        }

        stage('Frontend Build') {
            steps {
                script {
                    if (sh(script: 'command -v npm >/dev/null 2>&1', returnStatus: true) == 0) {
                        dir('DevOps-AppGestionDesProjets/frontend') {
                            sh 'npm ci && npm run build'
                        }
                    } else {
                        echo 'WARNING: npm not found on this agent, skipping frontend build. Install Node.js 20+ to enable this stage.'
                    }
                }
            }
        }
    }

    post {
        success {
            echo 'SUCCESS: tests passed, SonarQube Quality Gate OK, package built (frontend built if Node.js was available).'
        }
        failure {
            echo 'FAILURE: check the stage above for details (Quality Gate stage failure = SonarQube gate not OK, Package was skipped).'
        }
    }
}
