pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 30, unit: 'MINUTES')
    }

    stages {

        stage('Code Checkout') {
            steps {
                checkout scm

                script {
                    env.IMAGE_TAG = sh(
                        script: 'git rev-parse --short=12 HEAD',
                        returnStdout: true
                    ).trim()
                }

                sh '''
                    git remote get-url origin
                    git branch -r --points-at HEAD
                    git log -1 --oneline
                    test -f application/vote/Dockerfile
                    test -f application/result/Dockerfile
                    test -f application/worker/Dockerfile
                    echo "Checkout successful"
                '''
            }
        }

        stage('Build Vote Service') {
            steps {
                sh '''
                    docker build \
                    -t trustissues-vote:$IMAGE_TAG \
                    application/vote
                '''
            }
        }

        stage('Build Result Service') {
            steps {
                sh '''
                    docker build \
                    -t trustissues-result:$IMAGE_TAG \
                    application/result
                '''
            }
        }

        stage('Build Worker Service') {
            steps {
                sh '''
                    docker build \
                    -t trustissues-worker:$IMAGE_TAG \
                    application/worker
                '''
            }
        }

        stage('Verify Images') {
            steps {
                sh '''
                    for service in vote result worker
                    do
                        docker image inspect \
                        "trustissues-$service:$IMAGE_TAG" \
                        --format '{{.Id}}'
                    done

                    docker images --filter "reference=trustissues-*"
                '''
            }
        }
    }

    post {
        success {
            echo 'All three microservices built successfully.'
        }

        failure {
            echo 'Pipeline failed. Check the failed stage.'
        }
    }
}
