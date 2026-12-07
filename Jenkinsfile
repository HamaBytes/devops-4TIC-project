// Canonical pipeline for this repository (replaces the former
// scripts/Jenkinsfile, scripts/jenkinsfile and backend/jenkinsfile).
// Jenkins must be configured to use this Jenkinsfile from SCM
// (Pipeline script from SCM -> script path: Jenkinsfile).
// Requirements on the agent: Git, Java 17+ (project java.version = 17).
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

        stage('Backend Build & Test') {
            steps {
                dir('DevOps-AppGestionDesProjets/backend') {
                    sh './mvnw -B clean test'
                }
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
            echo 'SUCCESS: backend built and tested (frontend built if Node.js was available).'
        }
        failure {
            echo 'FAILURE: check the stage above for details.'
        }
    }
}
