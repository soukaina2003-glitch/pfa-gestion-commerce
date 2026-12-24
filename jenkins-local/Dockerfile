# Jenkins local pour le pipeline EcomFlow (backend + frontend)
FROM jenkins/jenkins:lts-jdk21

USER root

ARG MAVEN_VERSION=3.9.9
ARG NODE_VERSION=24.11.0
ARG GITLEAKS_VERSION=8.18.4
ARG TRIVY_VERSION=0.77.0

# Outils de base
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl gnupg git unzip xz-utils \
 && rm -rf /var/lib/apt/lists/*

# Docker CLI + Compose v2 (le daemon est celui de Docker Desktop via le socket monte)
RUN install -m 0755 -d /etc/apt/keyrings \
 && curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc \
 && chmod a+r /etc/apt/keyrings/docker.asc \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian $(. /etc/os-release && echo $VERSION_CODENAME) stable" > /etc/apt/sources.list.d/docker.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends docker-ce-cli docker-compose-plugin \
 && rm -rf /var/lib/apt/lists/*

# JDK 17 (outil "JDK17"), Maven 3.9 (outil "Maven-3.9"), Node 24 (outil "NodeJS-24"), Gitleaks et Trivy
RUN ARCH=$(dpkg --print-architecture) \
 && if [ "$ARCH" = "arm64" ]; then JA=aarch64; GL=arm64; TV=ARM64; NA=arm64; else JA=x64; GL=x64; TV=64bit; NA=x64; fi \
 && mkdir -p /opt/jdk17 /opt/node24 \
 && curl -fsSL "https://api.adoptium.net/v3/binary/latest/17/ga/linux/${JA}/jdk/hotspot/normal/eclipse" | tar -xz -C /opt/jdk17 --strip-components=1 \
 && curl -fsSL "https://archive.apache.org/dist/maven/maven-3/${MAVEN_VERSION}/binaries/apache-maven-${MAVEN_VERSION}-bin.tar.gz" | tar -xz -C /opt \
 && ln -s /opt/apache-maven-${MAVEN_VERSION} /opt/maven \
 && curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-${NA}.tar.xz" | tar -xJ -C /opt/node24 --strip-components=1 \
 && curl -fsSL "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_${GL}.tar.gz" | tar -xz -C /usr/local/bin gitleaks \
 && curl -fsSL "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-${TV}.tar.gz" | tar -xz -C /usr/local/bin trivy \
 && /opt/jdk17/bin/java -version && /opt/maven/bin/mvn -version && /opt/node24/bin/node -v && gitleaks version && trivy --version

USER jenkins

# Plugins requis par les deux Jenkinsfile + Stage View + config automatique (JCasC / Job DSL)
RUN jenkins-plugin-cli --plugins \
    workflow-aggregator git credentials-binding junit sonar nodejs timestamper \
    pipeline-stage-view configuration-as-code job-dsl

# Module buildx requis par docker build (BuildKit)
USER root
RUN apt-get update \
 && apt-get install -y --no-install-recommends docker-buildx-plugin \
 && rm -rf /var/lib/apt/lists/*
USER jenkins

USER root
RUN curl -fsSL -o /usr/local/bin/kubectl "https://dl.k8s.io/release/$(curl -fsSL https://dl.k8s.io/release/stable.txt)/bin/linux/$(dpkg --print-architecture)/kubectl" && chmod +x /usr/local/bin/kubectl
USER jenkins

# Pas d'assistant de demarrage : tout est configure par casc.yaml
ENV JAVA_OPTS="-Djenkins.install.runSetupWizard=false"
ENV CASC_JENKINS_CONFIG=/usr/share/jenkins/ref/casc/casc.yaml
COPY --chown=jenkins:jenkins casc.yaml /usr/share/jenkins/ref/casc/casc.yaml
