def versions = ['18', '20', '22']

pipeline {
    agent any
    options { timestamps(); timeout(time: 20, unit: 'MINUTES') }

    stages {
        stage('Checkout') {
            steps { checkout scm; sh 'git log -1 --oneline' }
        }
        stage('Setup') {
            steps {
                sh 'docker --version; mkdir -p reports artifacts'
                echo "PIPELINE 3 - Build versionne | Tag : ${env.TAG_NAME}"
            }
        }
        stage('Build') {
            steps { script {
                def b = [:]
                versions.each { v -> b["Node ${v}"] = {
                    sh """
                        docker build --build-arg NODE_VERSION=${v} -t monapp:${env.TAG_NAME}-node${v} . > reports/build-node${v}.log 2>&1
                        rc=\$?; cat reports/build-node${v}.log; exit \$rc
                    """
                } }
                parallel b
            } }
        }
        stage('Run (Docker)') {
            steps { script {
                def b = [:]
                versions.each { v -> b["Node ${v}"] = {
                    sh """
                        docker rm -f monapp-tag-node${v} || true
                        docker run -d -p 37${v}:3500 --name monapp-tag-node${v} monapp:${env.TAG_NAME}-node${v}
                    """
                } }
                parallel b
            } }
        }
        stage('Smoke Test') {
            steps { script {
                def b = [:]
                versions.each { v -> b["Node ${v}"] = {
                    sh """
                        bash scripts/smoke.sh http://host.docker.internal:37${v}/health > reports/smoke-node${v}.txt 2>&1
                        rc=\$?; cat reports/smoke-node${v}.txt; exit \$rc
                    """
                } }
                parallel b
            } }
        }
        stage('Archive Artifacts') {
            steps { script {
                versions.each { v ->
                    sh "docker logs monapp-tag-node${v} > reports/run-node${v}.log 2>&1 || true"
                    sh "docker save monapp:${env.TAG_NAME}-node${v} | gzip > artifacts/monapp-${env.TAG_NAME}-node${v}.tar.gz"
                }
            } }
        }
    }

    post {
        always {
            sh """
                { echo "Pipeline : 3 - TAG"; echo "Version : ${env.TAG_NAME}"; echo "Build : #${env.BUILD_NUMBER}"; echo "Statut : ${currentBuild.currentResult}"; } > reports/pipeline-report.txt || true
            """
            archiveArtifacts artifacts: 'reports/**, artifacts/**', allowEmptyArchive: true
            script { versions.each { v -> sh "docker rm -f monapp-tag-node${v} || true" } }
        }
    }
}