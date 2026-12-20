pipeline {
  agent any
  options { skipDefaultCheckout(true); disableConcurrentBuilds(); timestamps(); timeout(time: 90, unit: 'MINUTES') }
  triggers { githubPush() }
  parameters {
    string(name:'HUB', defaultValue:'', description:'Docker Hub username. Empty runs CI only.')
    booleanParam(name:'DEPLOY', defaultValue:false, description:'Deploy published images to the lab')
    booleanParam(name:'CLEAN', defaultValue:false, description:'After evidence collection delete the dedicated lab including test data')
  }
  stages {
    stage('Checkout') {
      steps {
        checkout scm
        script { env.IMAGE_TAG = sh(script:'git rev-parse --short=12 HEAD',returnStdout:true).trim() }
        sh 'git remote get-url origin; git branch -r --points-at HEAD; git log -1 --oneline; mkdir -p reports; rm -f reports/*.xml reports/*.png'
      }
    }
    stage('Python unit tests') {
      agent { docker { image 'python:3.11-slim'; reuseNode true } }
      steps { sh 'export HOME=/tmp; pip install --user -q pytest -r application/vote/requirements.txt; PYTHONPATH=application/vote python -m pytest -p no:cacheprovider tests/test_vote.py --junitxml=reports/vote.xml' }
    }
    stage('Result unit tests') {
      agent { docker { image 'node:22-slim'; reuseNode true } }
      steps { sh 'node --test --test-reporter=junit tests/result.test.js > reports/result.xml' }
    }
    stage('Worker unit tests') {
      agent { docker { image 'mcr.microsoft.com/dotnet/sdk:7.0'; reuseNode true } }
      steps { sh 'export HOME=/tmp DOTNET_CLI_HOME=/tmp; dotnet test tests/worker/Checks.csproj --logger "junit;LogFilePath=$PWD/reports/worker-unit.xml"' }
    }
    stage('Build images') {
      steps { sh 'for s in vote result worker; do docker build -t trustissues-$s:$IMAGE_TAG application/$s; done' }
    }
    stage('Worker integration and Selenium') { steps { sh 'bash ci/test.sh' } }
    stage('Publish tested images') {
      when { expression { params.HUB?.trim() } }
      steps {
        withCredentials([usernamePassword(credentialsId:'dockerhub',usernameVariable:'USER_ID',passwordVariable:'TOKEN')]) {
          sh '''
            set +x
            test "$USER_ID" = "$HUB"
            export DOCKER_CONFIG=$(mktemp -d)
            trap 'rm -rf "$DOCKER_CONFIG"' EXIT
            echo "$TOKEN" | docker login -u "$USER_ID" --password-stdin
            for s in vote result worker; do
              docker tag trustissues-$s:$IMAGE_TAG "$HUB/trustissues-$s:$IMAGE_TAG"
              docker push "$HUB/trustissues-$s:$IMAGE_TAG"
            done
          '''
        }
      }
    }
    stage('Deploy and measure') {
      when { expression { params.DEPLOY } }
      steps { sh 'bash ci/lab.sh' }
    }
    stage('Review and cleanup') {
      when { expression { params.DEPLOY && params.CLEAN } }
      steps { sleep time: 10, unit: 'MINUTES'; sh 'bash ci/cleanup.sh' }
    }
  }
  post {
    always {
      archiveArtifacts artifacts:'reports/**', allowEmptyArchive:true
      junit testResults:'reports/*.xml', allowEmptyResults:true
    }
  }
}
