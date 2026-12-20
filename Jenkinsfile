pipeline {
    agent any

    options {
        skipDefaultCheckout(true)
        timestamps()
        disableConcurrentBuilds()
    }

    stages {
        stage('Code Checkout') {
            steps {
                checkout scm
                sh '''
                    echo "Repository:"
                    git remote get-url origin

                    echo "Branch:"
                    git branch -r --points-at HEAD

                    echo "Commit:"
                    git log -1 --oneline

                    echo "Application Structure:"
                    ls -la application/

                    test -f application/vote/Dockerfile
                    test -f application/result/Dockerfile
                    test -f application/worker/Dockerfile

                    echo "Source checkout successful"
                '''
            }
        }
    }

    post {
        success {
            echo 'Pipeline completed successfully.'
        }
        failure {
            echo 'Pipeline failed. Review build logs.'
        }
    }
}
