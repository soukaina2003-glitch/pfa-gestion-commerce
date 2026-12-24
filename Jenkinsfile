def runMaven(String arguments, boolean returnStatus = false) {
    boolean wrapperAvailable = fileExists('.mvn/wrapper/maven-wrapper.jar') &&
        fileExists('.mvn/wrapper/maven-wrapper.properties')
    String executable = wrapperAvailable ? (isUnix() ? './mvnw' : 'mvnw.cmd') : 'mvn'

    if (isUnix()) {
        return sh(script: "${executable} ${arguments}", returnStatus: returnStatus)
    }
    return bat(script: "${executable} ${arguments}", returnStatus: returnStatus)
}

def runCommand(String unixCommand, String windowsCommand, boolean returnStatus = false) {
    if (isUnix()) {
        return sh(script: unixCommand, returnStatus: returnStatus)
    }
    return bat(script: windowsCommand, returnStatus: returnStatus)
}

pipeline {
    agent any

    triggers {
        githubPush()
        pollSCM('H/2 * * * *')
    }

    options {
        disableConcurrentBuilds()
        timeout(time: 60, unit: 'MINUTES')
        timestamps()
    }

    tools {
        jdk 'JDK17'
        maven 'Maven-3.9'
    }

    parameters {
        string(name: 'SONARQUBE_SERVER', defaultValue: 'SonarQube', description: 'Nom du serveur configuré dans Jenkins > SonarQube installations.')
        string(name: 'NVD_API_KEY_CREDENTIALS_ID', defaultValue: '', description: 'ID Jenkins secret text NVD (optionnel; améliore la limite API).')
        booleanParam(name: 'SECURITY_BLOCKING', defaultValue: true, description: 'Si coche, un echec de SECURITY bloque le pipeline. Decoche = le stage devient instable et DEPLOY continue.')
        booleanParam(name: 'RUN_DEPENDENCY_CHECK', defaultValue: false, description: 'Lancer Dependency-Check meme sans cle NVD (tres lent, plus de 30 minutes).')
    }

    environment {
        DOCKER_BUILDKIT = '1'
        NVD_API_KEY = ''
    }

    stages {
        stage('CHECKOUT') {
            options {
                timeout(time: 5, unit: 'MINUTES')
            }
            steps {
                checkout scm
                script {
                    if (isUnix()) {
                        env.GIT_COMMIT = sh(script: 'git rev-parse HEAD', returnStdout: true).trim()
                    } else {
                        env.GIT_COMMIT = bat(script: '@git rev-parse HEAD', returnStdout: true).trim().readLines().last()
                    }
                    String branch = env.BRANCH_NAME ?: env.GIT_LOCAL_BRANCH
                    if (!branch?.trim()) {
                        if (isUnix()) {
                            branch = sh(script: 'git name-rev --name-only HEAD', returnStdout: true).trim()
                        } else {
                            branch = bat(script: '@git name-rev --name-only HEAD', returnStdout: true).trim().readLines().last()
                        }
                    }
                    echo "Checkout terminé : branche=${branch}, commit=${env.GIT_COMMIT}"
                }
            }
        }

        stage('BUILD') {
            options {
                timeout(time: 15, unit: 'MINUTES')
            }
            steps {
                script {
                    runMaven('clean compile')
                    runMaven('package -DskipTests')
                    env.BACKEND_IMAGE = "ecommerce-backend:${env.BUILD_NUMBER}-${env.GIT_COMMIT.take(12)}"
                }
                archiveArtifacts artifacts: 'target/*.jar', fingerprint: true
            }
        }

        stage('QUALITY') {
            options {
                timeout(time: 25, unit: 'MINUTES')
            }
            tools {
                jdk 'JDK21'
            }
            steps {
                script {
                    withSonarQubeEnv(params.SONARQUBE_SERVER) {
                        runMaven('clean verify sonar:sonar')
                    }
                    timeout(time: 10, unit: 'MINUTES') {
                        waitForQualityGate abortPipeline: true
                    }
                }
            }
            post {
                always {
                    junit testResults: 'target/surefire-reports/*.xml, target/failsafe-reports/*.xml', allowEmptyResults: true
                    archiveArtifacts artifacts: 'target/surefire-reports/**, target/failsafe-reports/**, target/site/jacoco/**', allowEmptyArchive: true, fingerprint: true
                }
            }
        }

        stage('SECURITY') {
            options {
                timeout(time: 30, unit: 'MINUTES')
            }
            steps {
                script {
                    if (isUnix()) {
                        sh 'mkdir -p reports/security'
                    } else {
                        bat 'if not exist reports\\security mkdir reports\\security'
                    }

                    int dependencyCheckStatus
                    if (params.NVD_API_KEY_CREDENTIALS_ID?.trim()) {
                        withCredentials([string(credentialsId: params.NVD_API_KEY_CREDENTIALS_ID, variable: 'NVD_API_KEY')]) {
                            dependencyCheckStatus = runMaven('org.owasp:dependency-check-maven:12.1.0:check', true)
                        }
                    } else if (params.RUN_DEPENDENCY_CHECK) {
                        dependencyCheckStatus = runMaven('org.owasp:dependency-check-maven:12.1.0:check', true)
                    } else {
                        echo 'Dependency-Check ignore : aucune cle NVD (tres lent sans cle). Renseignez NVD_API_KEY_CREDENTIALS_ID ou cochez RUN_DEPENDENCY_CHECK.'
                        dependencyCheckStatus = 0
                    }

                    int gitleaksStatus = runCommand(
                        'gitleaks detect --source . --redact --report-format json --report-path reports/security/gitleaks.json --exit-code 1',
                        'gitleaks detect --source . --redact --report-format json --report-path reports\\security\\gitleaks.json --exit-code 1',
                        true
                    )
                    int trivyStatus = runCommand(
                        'trivy fs --scanners vuln --severity CRITICAL --exit-code 1 --format json --output reports/security/trivy.json .',
                        'trivy fs --scanners vuln --severity CRITICAL --exit-code 1 --format json --output reports\\security\\trivy.json .',
                        true
                    )

                    if (dependencyCheckStatus != 0 || gitleaksStatus != 0 || trivyStatus != 0) {
                        if (params.SECURITY_BLOCKING) {
                            error("Controles de securite en echec (Dependency-Check=${dependencyCheckStatus}, Gitleaks=${gitleaksStatus}, Trivy=${trivyStatus}). Voir les rapports archives.")
                        }
                        unstable("Controles de securite en echec mais non bloquants (Dependency-Check=${dependencyCheckStatus}, Gitleaks=${gitleaksStatus}, Trivy=${trivyStatus}). Voir les rapports archives.")
                    }
                }
            }
            post {
                always {
                    archiveArtifacts artifacts: 'reports/security/**, target/dependency-check/**', allowEmptyArchive: true, fingerprint: true
                }
            }
        }

        stage('DEPLOY') {
            steps {
                script {
                    env.IMG = "${env.REGISTRY_PREFIX}/ecomflow-backend:${env.BUILD_NUMBER}-${env.GIT_COMMIT.take(12)}"
                }
                sh 'docker build -t "$IMG" .'
                sh 'trivy image --severity CRITICAL --exit-code 1 "$IMG"'
                withCredentials([usernamePassword(credentialsId: 'registry', usernameVariable: 'U', passwordVariable: 'P')]) {
                    sh 'echo "$P" | docker login "${REGISTRY_PREFIX%%/*}" -u "$U" --password-stdin && docker push "$IMG"'
                }
                sh 'sh ci/deploy.sh backend "$IMG" dev'
                sh 'sh ci/deploy.sh backend "$IMG" recette'
            }
        }

        stage('PRODUCTION') {
            steps {
                timeout(time: 15, unit: 'MINUTES') {
                    input message: 'Déployer backend en production ?', ok: 'Déployer'
                }
                sh 'sh ci/deploy.sh backend "$IMG" prod'
            }
        }
    }

    post {
        always {
            deleteDir()
        }
    }
}
