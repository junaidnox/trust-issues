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

The runtime and compiler match.


## 03 · First Jenkins build

**Build #1 passed in 4.2 seconds.** An administrator started the job manually. Jenkins ran the commands as the Linux account `jenkins` in its own workspace (the folder assigned to this job).

```mermaid
flowchart TD
  A[Manual start] --> B[Verify Environment]
  B --> C[Verify Docker]
  C --> D[Run Container]
  D --> E[Success in 4.2 seconds]
  style E fill:#d1fae5,color:#064e3b,stroke:#059669
```

| Stage | What the console confirmed |
| --- | --- |
| Verify Environment | `whoami` returned `jenkins`. Git 2.43.0 and OpenJDK 21.0.13.1 were available. |
| Verify Docker | The Docker client and server both reported 29.1.3. |
| Run Container | `docker run --rm hello-world` printed `Hello from Docker!` and the job ended with `Finished: SUCCESS`. |

### Why the first Docker check failed

The Docker client was installed, but the Jenkins account lacked permission to use `/var/run/docker.sock` (the local connection to Docker Engine). Adding the account to the Docker group and restarting Jenkins fixed the error. The successful container run verified the fix inside a job.

**Lab limitation.** Docker group membership gives the runner root-equivalent access to the host. Only trusted jobs belong on this runner.

### Build evidence

![Jenkins Build Time Trend showing a green check for build 1 and a duration of 4.2 seconds](https://github.com/user-attachments/assets/a9bd8dcb-f31e-404c-87ad-93f6838d0c27)

<details>
<summary>Initial Jenkins 2.580.3 dashboard before the first job</summary>

![Empty Jenkins dashboard with two idle executors](https://github.com/user-attachments/assets/0ea9b9f0-9009-4a82-aa40-97fb9f2f72b6)

</details>

## 04 · Planned application pipeline

The first build tested the environment. The following stages still need verification with the application.

```mermaid
flowchart TD
  A[GitHub push] -->|Webhook| B[Jenkins checkout]
  B --> C[Build and unit tests]
  C --> D[Publish images to Docker Hub]
  D --> E[Selenium tests on a temporary deployment]
  E -->|Tests pass| F[Deploy to Minikube]
  G[Locust traffic] --> F
  F --> H[Prometheus metrics]
  H --> I[Grafana dashboards]
  I --> J[Save results and clean up]
```
