// Versions de Node testées en parallèle (une seule pour les PR, pour aller vite)
def getVersions() {
    return env.CHANGE_ID ? ['20'] : ['18', '20', '22']
}

// Lance un bloc de commandes en parallèle, une branche par version
def forEachVersion(Closure body) {
    def branches = [:]
    getVersions().each { v ->
        branches["Node ${v}"] = { body(v) }
    }
    parallel branches
}

pipeline {
    agent any

    options {
        timestamps()
        timeout(time: 20, unit: 'MINUTES')
    }

    stages {

        stage('Checkout') {
            steps {
                checkout scm
                sh 'git log -1 --oneline'
            }
        }

        stage('Setup') {
            steps {
                script {
                    env.IMAGE_TAG = env.TAG_NAME ?: "build-${env.BUILD_NUMBER}"
                    env.FLOW = env.CHANGE_ID ? 'PR (Build & Smoke)' :
                               env.TAG_NAME  ? 'TAG (Build versionne)' :
                                               'PUSH (Build complet)'
                }
                sh '''
                    docker --version
                    mkdir -p reports
                '''
                echo "Flux : ${env.FLOW} | Branche : ${env.BRANCH_NAME} | Tag image : ${env.IMAGE_TAG}"
            }
        }

        stage('Build') {
            steps {
                script {
                    forEachVersion { v ->
                        sh """
                            docker build --build-arg NODE_VERSION=${v} -t monapp:${env.IMAGE_TAG}-node${v} . > reports/build-node${v}.log 2>&1
                            rc=\$?
                            cat reports/build-node${v}.log
                            exit \$rc
                        """
                    }
                }
            }
        }

        stage('Run (Docker)') {
            steps {
                script {
                    forEachVersion { v ->
                        def port = 3500 + v.toInteger()
                        sh """
                            docker rm -f monapp-node${v} || true
                            docker run -d -p ${port}:3500 --name monapp-node${v} monapp:${env.IMAGE_TAG}-node${v}
                        """
                    }
                }
            }
        }

        stage('Smoke Test') {
            steps {
                script {
                    forEachVersion { v ->
                        def port = 3500 + v.toInteger()
                        sh """
                            bash scripts/smoke.sh http://host.docker.internal:${port}/health > reports/smoke-node${v}.txt 2>&1
                            rc=\$?
                            cat reports/smoke-node${v}.txt
                            exit \$rc
                        """
                    }
                }
            }
        }

        stage('Archive Artifacts') {
            steps {
                script {
                    forEachVersion { v ->
                        sh "docker logs monapp-node${v} > reports/run-node${v}.log 2>&1 || true"
                    }
                    if (env.TAG_NAME) {
                        sh """
                            mkdir -p artifacts
                            docker save monapp:${env.IMAGE_TAG}-node20 | gzip > artifacts/monapp-${env.IMAGE_TAG}.tar.gz
                        """
                    }
                }
            }
        }
    }

    post {
        always {
            // Rapport de pipeline + archivage (même si un stage a échoué)
            sh """
                {
                  echo "Pipeline : ${env.JOB_NAME}"
                  echo "Build    : #${env.BUILD_NUMBER}"
                  echo "Flux     : ${env.FLOW}"
                  echo "Branche  : ${env.BRANCH_NAME}"
                  echo "Statut   : ${currentBuild.currentResult}"
                } > reports/pipeline-report.txt || true
            """
            archiveArtifacts artifacts: 'reports/**, artifacts/**', allowEmptyArchive: true, fingerprint: true

            // Cleanup
            script {
                getVersions().each { v ->
                    sh "docker rm -f monapp-node${v} || true"
                }
            }
        }
    }
}