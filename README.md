# TrustIssues

> Because production has trust issues.

A cloud security project exploring secure software delivery, container authenticity, Kubernetes policy enforcement, and application reliability on AWS.

## 01 · EC2 and Docker setup

The lab runs on one AWS EC2 instance with Ubuntu 24.04.5 LTS, 2 vCPUs, 7.6 GiB of RAM and a 96 GiB root filesystem. Git 2.43.0 was already installed.

### Reproduce the Docker check

```bash
sudo apt update
sudo apt install -y docker.io
sudo systemctl enable --now docker
sudo systemctl is-active docker
sudo docker version
sudo docker run --rm hello-world
```

The service reported `active`. The client and server both reported version 29.1.3. Docker pulled the missing image from Docker Hub and printed **Hello from Docker!** The `--rm` flag removes the stopped container and keeps the downloaded image.

### Setup issue

Pasting the service command twice on one line joined `docker` and `sudo`. The service manager looked for `dockersudo.service`. Running the command once on its own line fixed the error.


## 02 · Docker cleanup and Java verification

After reconnecting to EC2, `sudo docker images` listed `hello-world:latest`. Both `sudo docker ps` and `sudo docker ps -a` returned only column headers. `sudo docker system df` confirmed one image, zero containers, zero volumes and no build cache. This matches the expected effect of `--rm`.

| Java check | Observed result |
| --- | --- |
| `java -version` | OpenJDK 21.0.13.1 |
| `javac -version` | 21.0.13.1 |
| `readlink -f $(which java)` | `/usr/lib/jvm/java-21-openjdk-amd64/bin/java` |

The runtime and compiler match. Jenkins installation is the next step.


## 03 · Jenkins and Docker

Jenkins 2.580.3 started on EC2. The first Docker check under the Jenkins account returned a permission error on /var/run/docker.sock. Only the client version appeared.

Adding the Jenkins account to the docker group and restarting Jenkins resolved the error. Running `sudo -u jenkins docker version` then returned version 29.1.3 for both client and server. This group grants root-equivalent host access, so this lab runner should only execute trusted jobs.

**Environment test** — Jenkins recorded build #1 as successful in 4.2 seconds. This was a manual environment check. GitHub-triggered application builds remain unverified.
