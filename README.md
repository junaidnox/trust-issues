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

<details>
<summary>Jenkins job status for the manual environment check</summary>

![TrustIssues Environment Test with successful build 1](https://github.com/user-attachments/assets/8ad84c36-8679-4337-a63f-3cb199095657)

</details>

## 04 · Voting application on EC2

The lab uses Docker’s [Example Voting App at revision 63e9150](https://github.com/dockersamples/example-voting-app/tree/63e9150ca17af4ed05880d4245e486481f73fcb4). I ran the five services manually with Docker Compose before connecting the application to Jenkins.

### How a vote reaches the dashboard

```mermaid
flowchart TD
  V[Python voting page] -->|Queues a vote| R[(Redis)]
  R -->|Delivers vote| W[.NET worker]
  W -->|Stores choice| P[(PostgreSQL)]
  P -->|Returns counts| N[Node.js results page]
```

Jenkins already occupied port 8080. In a separate Compose file, I mapped the voting page to `127.0.0.1:5000` and results to `127.0.0.1:5001` for access through SSH. I removed the Node.js debugger port and started the results service with `node server.js`.

| Check | Observation |
| --- | --- |
| Container status | All five services were running. Vote, Redis and PostgreSQL reported healthy. |
| Storage | Compose created the db-data volume. Vote totals survived container replacement. |
| Results page | The page displayed **No votes yet**. The equal split is the default display before the first vote. |

![Compose status showing five running services and local port mappings](https://github.com/user-attachments/assets/a9997b25-995e-4758-9fac-3912af355630)

<details>
<summary>Results before the first vote</summary>

![Cats and Dogs each show 50 percent while the counter says No votes yet](https://github.com/user-attachments/assets/8645d18b-8a24-4b21-bf21-9641034b54fe)

</details>

### Manual voting test

The first browser session selected Cats. The dashboard showed 100% Cats. A second session in Chrome Incognito selected Dogs. The dashboard then showed **2 votes** split equally. The count distinguishes this result from the empty dashboard, which also displayed 50/50.

| Selection | Dashboard |
| --- | --- |
| ![Cats selected](https://github.com/user-attachments/assets/72f19012-85ae-4d0d-9c46-9f35bfc4d8ef) | ![Cats 100%, Dogs 0%](https://github.com/user-attachments/assets/306eb4f6-7966-4d80-8824-ad65c02d8a61) |
| ![Dogs selected in Incognito](https://github.com/user-attachments/assets/fce51b45-2438-49b0-8219-dec0e69c5f82) | ![Two votes split equally](https://github.com/user-attachments/assets/ded81ca7-01d3-4d8c-bc6d-6cdd3572e24d) |

### Did both votes survive container replacement?

**Yes.** I queried PostgreSQL, removed all five containers and both networks with Compose, kept the named volume, then recreated the services on the same EC2 host. The new PostgreSQL container reused the existing data.

| PostgreSQL vote code | Before removal | After recreation |
| --- | ---: | ---: |
| a | 1 | 1 |
| b | 1 | 1 |
| **Total** | **2** | **2** |

The same query ran before and after the test.

```sql
SELECT vote, COUNT(*) FROM votes GROUP BY vote;
```

The check verified vote totals across container replacement. It did not test recovery from disk loss or uninterrupted availability. The application was offline during recreation.

## 05 · Planned application pipeline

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
