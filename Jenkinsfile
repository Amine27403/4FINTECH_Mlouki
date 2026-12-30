pipeline {
    agent any

    tools {
        jdk 'JAVA_HOME'
        maven 'M2_HOME'
    }

    parameters {
        booleanParam(name: 'TEST_COMPOSE', defaultValue: false, description: 'Tester la stack complete avec Docker Compose avant le push')
    }

    triggers {
        pollSCM('H/2 * * * *')
    }

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '10'))
        timeout(time: 60, unit: 'MINUTES')
    }

    environment {
        DOCKERHUB = credentials('dockerhub')
        BACKEND_IMAGE = "${DOCKERHUB_USR}/mloukiamine_4fintech3_gestionprojets-backend:${BUILD_NUMBER}"
        FRONTEND_IMAGE = "${DOCKERHUB_USR}/mloukiamine_4fintech3_gestionprojets-frontend:${BUILD_NUMBER}"
        VM = 'http://192.168.33.10'
    }

    stages {
        stage('Build') {
            steps {
                dir('backend') {
                    retry(3) {
                        sh 'mvn -B clean compile'
                    }
                }
            }
        }

        stage('Tests') {
            steps {
                dir('backend') {
                    sh 'mvn -B test'
                }
            }
            post {
                always {
                    junit allowEmptyResults: true, testResults: 'backend/target/surefire-reports/*.xml'
                }
            }
        }

        stage('SonarQube') {
            steps {
                dir('backend') {
                    withSonarQubeEnv('sonarqube') {
                        sh 'mvn -B org.sonarsource.scanner.maven:sonar-maven-plugin:sonar'
                        sh 'timeout 300 bash ../scripts/attendre-sonar.sh target/sonar/report-task.txt'
                    }
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Package') {
            steps {
                dir('backend') {
                    sh 'mvn -B package -DskipTests'
                }
                archiveArtifacts artifacts: 'backend/target/backend.jar', fingerprint: true
            }
        }

        stage('Images Docker') {
            steps {
                sh 'docker build -t $BACKEND_IMAGE backend'
                retry(3) {
                    sh 'docker build -t $FRONTEND_IMAGE frontend'
                }
            }
        }

        stage('Scan de securite') {
            steps {
                catchError(buildResult: 'SUCCESS', stageResult: 'UNSTABLE') {
                    timeout(time: 20, unit: 'MINUTES') {
                        retry(4) {
                            sh 'docker image inspect anchore/grype:latest > /dev/null 2>&1 || docker pull -q anchore/grype:latest'
                        }
                        sh '''
                            docker run --rm \
                              -v /var/run/docker.sock:/var/run/docker.sock \
                              -v grype-db:/db -e GRYPE_DB_CACHE_DIR=/db \
                              -e GRYPE_DB_MAX_UPDATE_CHECK_FREQUENCY=720h \
                              -e GRYPE_DB_UPDATE_DOWNLOAD_TIMEOUT=15m \
                              -e GRYPE_DB_VALIDATE_AGE=false \
                              -e GRYPE_CHECK_FOR_APP_UPDATE=false \
                              anchore/grype:latest "docker:$BACKEND_IMAGE" -o table > scan-backend.txt
                        '''
                        archiveArtifacts artifacts: 'scan-backend.txt'
                    }
                }
            }
        }

        stage('Test Docker Compose') {
            when {
                expression { params.TEST_COMPOSE }
            }
            steps {
                sh 'docker compose -p test-ci up -d --no-build --wait --wait-timeout 240'
                sh 'bash scripts/smoke-test.sh $VM:8083 $VM:8081'
            }
            post {
                always {
                    sh 'docker compose -p test-ci down -v'
                }
            }
        }

        stage('Push Docker Hub') {
            steps {
                sh 'echo "$DOCKERHUB_PSW" | docker login -u "$DOCKERHUB_USR" --password-stdin'
                retry(3) {
                    sh 'docker push $BACKEND_IMAGE'
                    sh 'docker push $FRONTEND_IMAGE'
                }
            }
            post {
                always {
                    sh 'docker logout'
                }
            }
        }

        stage('Deploiement Kubernetes') {
            steps {
                sh 'bash scripts/deploy-k8s.sh $BACKEND_IMAGE $FRONTEND_IMAGE'
            }
        }

        stage('Test fonctionnel') {
            steps {
                sh 'bash scripts/smoke-test.sh $VM:30080 $VM:30081'
            }
        }
    }

    post {
        always {
            sh 'docker rmi $BACKEND_IMAGE $FRONTEND_IMAGE || true'
            catchError(buildResult: null, stageResult: null) {
                mail to: 'etudiant@devops.local',
                     from: 'jenkins@devops.local',
                     subject: "${currentBuild.currentResult} : ${env.JOB_NAME} #${env.BUILD_NUMBER}",
                     body: "Resultat : ${currentBuild.currentResult}\nDetails : ${env.BUILD_URL}"
            }
        }
    }
}
