<h1 align="center">TrustIssues</h1>
<p align="center"><strong>Because production has trust issues.</strong></p>
<p align="center">A cloud security lab by Muhammad Junaid · AWS EC2 · Jenkins · Docker · Minikube · Prometheus · Grafana</p>

[See the experiment](#the-5050-trap) · [Follow a vote](#follow-a-vote) · [Run the lab](#run-the-lab) · [Inspect the pipeline](#what-jenkins-verified) · [View the roadmap](#next-experiments)



## Delivery map

| Track | Current state | Evidence |
| --- | --- | --- |
| Application | Complete | Five Compose services and persistent vote recovery were verified on EC2. |
| CI quality gate | Complete | Jenkins build #5 passed 12 tests with zero failures. |
| Container build | Complete | Jenkins Buildx run #4 built Vote, Result and Worker images from one commit. |
| Supply-chain controls | Implemented | SBOM, Trivy, Cosign and GHCR release workflows are in .github/workflows. |
| Kubernetes admission | Implemented | Kyverno policies define requirements for non-root workloads and signed images in security/policies. |
| Docker Hub | Published | Vote, Result and Worker pushed to aflatoon985 with tag 9eab23c1a659. |
| Kubernetes and Grafana | Measured | Build #10 handled 68,520 requests with zero Locust failures. Ready Vote replicas went from one to three and back to one. |
| GitHub webhook | Verified | Redelivery of push fd8d303 triggered Jenkins #11. It passed in 44 seconds. |
| Cleanup | Deferred | Resources remain available for the live demo. |

[Measured results and screenshot checklist](docs/lab-evidence.md)

Start with [security controls](security/README.md), [Kyverno policies](security/policies/), [Kubernetes manifests](k8s/), and the [lab runbook](LAB.md).

## Five containers disappeared. Did the votes survive?

**Both votes survived.** I removed the entire running application on one EC2 server, kept its database volume, and brought the five services back. PostgreSQL returned the same counts. The application went offline during the test.

| Application | Storage | Automation |
| :--- | :--- | :--- |
| **5 services** running on EC2 | **2 of 2 votes** retained | **3 images** built by Jenkins |
| [Compose configuration](application/docker-compose.yml) | [Database check](#replace-the-containers-keep-the-votes) | [Jenkinsfile](Jenkinsfile) |

## The 50/50 trap

These two dashboards show identical percentages. Only one represents a tie.

| Before anyone voted | After two browser sessions voted |
| :---: | :---: |
| ![Empty poll showing the default equal split](https://github.com/user-attachments/assets/8645d18b-8a24-4b21-bf21-9641034b54fe) | ![Two votes split equally between Cats and Dogs](https://github.com/user-attachments/assets/ded81ca7-01d3-4d8c-bc6d-6cdd3572e24d) |
| **No votes yet** | **2 votes** |

I picked **Cats** in one browser session, then **Dogs** in a separate Incognito session. The Cats share went from 100% to 50%. A test that checked only the final percentages could pass on an empty database. That’s why the count matters.

<details>
<summary>See the two choices and the first result</summary>

| First selection | First result |
| --- | --- |
| ![Cats selected](https://github.com/user-attachments/assets/72f19012-85ae-4d0d-9c46-9f35bfc4d8ef) | ![Cats at 100 percent](https://github.com/user-attachments/assets/306eb4f6-7966-4d80-8824-ad65c02d8a61) |

![Dogs selected in a second browser session](https://github.com/user-attachments/assets/fce51b45-2438-49b0-8219-dec0e69c5f82)

</details>

## Follow a vote

The voting page hands off each choice to a queue (a temporary waiting line). A background worker takes the choice from the queue and saves it. The results page reads the totals from the database.

```mermaid
sequenceDiagram
    participant V as Vote · Python
    participant Q as Redis
    participant W as Worker · .NET
    participant D as PostgreSQL
    participant R as Results · Node.js
    V->>Q: Queue Cats
    W->>Q: Request next vote
    Q-->>W: Cats
    W->>D: Save choice
    R->>D: Read totals
    D-->>R: Cats 1 · Dogs 0
    Note over D,R: After the second vote
    R->>D: Read totals again
    D-->>R: Cats 1 · Dogs 1
```

Explore the source in order of execution · [Voting page](application/vote/app.py) → [Worker](application/worker/Program.cs) → [Results server](application/result/server.js)

## Replace the containers, keep the votes

The database container and its data have different lifetimes. A **named volume** is a storage location Docker can reconnect to a replacement container.

```mermaid
flowchart TD
    A[Original PostgreSQL container] -->|Writes two votes| V[(db-data volume)]
    A -->|Compose down| B[Five containers removed]
    B -->|Compose up| C[New PostgreSQL container]
    V -->|Same volume mounted again| C
    C --> D[Two votes recovered]
    classDef keep fill:#ccfbf1,stroke:#0f766e,color:#134e4a
    classDef stop fill:#ffedd5,stroke:#c2410c,color:#7c2d12
    class V,D keep
    class B stop
```

| Database value | Before removal | After recreation |
| --- | ---: | ---: |
| `a` | 1 | 1 |
| `b` | 1 | 1 |
| **Total** | **2** | **2** |

**Test scope.** The same EC2 host and disk remained available. This experiment leaves backup recovery, disk failure and continuous availability untested.

## Run the lab

Use a disposable Linux environment with Git, Docker Engine and Compose v2. The sample uses development credentials. Keep it local and use test data.

```bash
git clone https://github.com/junaidnox/trust-issues.git
cd trust-issues/application
sudo docker compose up -d --build --wait
sudo docker compose ps
```

Open [Vote](http://127.0.0.1:5000) and [Results](http://127.0.0.1:5001). For a remote host, forward both ports over SSH first. Cast one vote in each of two separate browser sessions.

<details>
<summary>Reproduce the database check on a disposable stack</summary>

Run these steps from the same application directory. This interrupts the lab while Compose replaces the containers. Leave the volume intact and avoid new votes between queries.

```bash
count_votes() {
  sudo docker compose exec -T db psql -U postgres -d postgres \
    -c 'SELECT vote, COUNT(*) FROM votes GROUP BY vote ORDER BY vote;'
}
count_votes &&
sudo docker compose down &&
sudo docker compose up -d --wait &&
count_votes
```

Compare both groups before and after. A fresh checkout may use a different Compose project name and therefore a different volume from an earlier experiment.

</details>

<details>
<summary>Inspect the EC2 deployment and networking choices</summary>

Jenkins used port 8080. I moved the voting and results pages to ports 5000 and 5001, bound both to the host’s loopback address (local access only), and used SSH forwarding from my laptop. I removed the published Node.js debugger port and ran the results server with `node server.js`.

![Compose status showing five services and both loopback bindings](https://github.com/user-attachments/assets/a9997b25-995e-4758-9fac-3912af355630)

</details>

## Can the browser tell zero votes from a tie?

**Jenkins #5 · 12 passed · 0 failed · 0 skipped** · [Tested commit](https://github.com/junaidnox/trust-issues/commit/8ea4b23ef5f343a6f9b2c1742a58fe9516058bc3) · [Lab guide](LAB.md)

Both screens show 50% for Cats. Only the count tells us whether anyone voted. [Selenium](tests/test_ui.py) checked the count and percentage together in an isolated stack.

| Empty poll | First vote | Second voter |
| --- | --- | --- |
| ![Empty poll](docs/build-5/empty.png) | ![One Cat vote](docs/build-5/a.png) | ![Two votes tied](docs/build-5/b.png) |
| 0 votes, 50% Cats | 1 vote, 100% Cats | 2 votes, 50% Cats |

Ten unit tests covered Python, JavaScript and C#. The [Worker integration test](tests/test_worker.py) changed one voter's choice through Redis and checked the saved row in PostgreSQL. The browser test then exercised the full application. This manual run skipped publication, deployment and cluster cleanup.

## What Jenkins verified

| Job | How it started | Evidence |
| --- | --- | --- |
| `TrustIssues-Environment-Test` | Manual | Build #1 ran the Docker sample container in a **4.2-second** job. |
| `TrustIssues-CICD` | Manual | Jenkins fetched [revision c5af5db](https://github.com/junaidnox/trust-issues/commit/c5af5db4a743b1fc11820790f24b2eb3f7104042) from `origin/main` and found the Vote, Worker and Result Dockerfiles. |
| `TrustIssues-CICD` #4 | Manual | Built and inspected three local images at [9cb71b689a16](https://github.com/junaidnox/trust-issues/commit/9cb71b689a16). |

### Why the Worker failed on the first attempt

The legacy builder left the Worker platform argument empty. After installing Docker Buildx, I reran the pipeline. All three images share the same source tag. The local IDs below identify the outputs on this EC2 instance.

| Vote | Result | Worker |
| --- | --- | --- |
| `7dca61d89dcc` | `8fb01a6eea56` | `ad9a6f9e7345` |

The initial Compose deployment was manual. Jenkins subsequently published all three application images to Docker Hub.

```mermaid
flowchart TD
    A[GitHub push] -->|HTTP 200| B[Smee relay]
    B --> C[EC2 relay forwards signed JSON]
    C --> D[Jenkins webhook starts CI]
    M[Manual start] --> D
    D --> E[Read main and record revision]
    E --> F[Check three Dockerfiles]
    F --> G[Build and inspect three images]
    classDef pass fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef wait fill:#fef3c7,stroke:#b45309,color:#78350f
    class M,D,E,F,G pass
    class A,B,C wait
```

The original relay returned HTTP 405 from Jenkins. The revised EC2 forwarder sent the JSON body with GitHub event and signature headers. Jenkins returned HTTP 200, found fd8d303 on main and started build #11. Push builds default to CI only. For the measured deployment, build #10 used HUB=aflatoon985, DEPLOY=true and CLEAN=false.

<details>
<summary>Build screenshots and the Docker permission fix</summary>

The Jenkins account could run the Docker client but could not reach Docker Engine through `/var/run/docker.sock`. Adding the account to the Docker group and restarting Jenkins let the job run `hello-world`.

**Security trade-off.** This lab runner has root-equivalent host access through Docker. Keep untrusted builds off it. A separate, isolated build agent is a future improvement.

![Jenkins environment check completed in 4.2 seconds](https://github.com/user-attachments/assets/a9bd8dcb-f31e-404c-87ad-93f6838d0c27)

| Before the first job | Successful environment test |
| --- | --- |
| ![Initial Jenkins dashboard](https://github.com/user-attachments/assets/0ea9b9f0-9009-4a82-aa40-97fb9f2f72b6) | ![Environment test status](https://github.com/user-attachments/assets/8ad84c36-8679-4337-a63f-3cb199095657) |

</details>

<details>
<summary>Host specifications and original setup checks</summary>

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


### Docker cleanup and Java verification

After reconnecting to EC2, `sudo docker images` listed `hello-world:latest`. Both `sudo docker ps` and `sudo docker ps -a` returned only column headers. `sudo docker system df` confirmed one image, zero containers, zero volumes and no build cache. This matches the expected effect of `--rm`.

| Java check | Observed result |
| --- | --- |
| `java -version` | OpenJDK 21.0.13.1 |
| `javac -version` | 21.0.13.1 |
| `readlink -f $(which java)` | `/usr/lib/jvm/java-21-openjdk-amd64/bin/java` |

The runtime and compiler match.

</details>

## Next experiments

- After the demo, verify delayed cleanup and record remaining storage and image tags.
- Repeat the matched load trials to measure run-to-run variation.
- Separately verify signed releases and Kyverno admission decisions before claiming enforcement.

## Credits

Docker’s [Example Voting App](https://github.com/dockersamples/example-voting-app/tree/63e9150ca17af4ed05880d4245e486481f73fcb4) supplies the application code. Its [original license](application/LICENSE) is included.

My work covers the EC2 environment, Compose networking changes, Jenkins integration, test design and documented results.
