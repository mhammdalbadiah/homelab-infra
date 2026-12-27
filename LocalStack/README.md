# LocalStack on Fedora Server 45 (Podman + podman-compose)

![Fedora](https://img.shields.io/badge/Fedora_Server-45-51A2DA?logo=fedora&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-podman--compose-892CA0?logo=podman&logoColor=white)
![LocalStack](https://img.shields.io/badge/LocalStack-3.8-1D1D1D)
![AWS CLI](https://img.shields.io/badge/AWS_CLI-v2-FF9900?logo=amazonwebservices&logoColor=white)

Local AWS cloud emulator on my own hardware. I use it to practice AWS services without paying a cent or needing an internet connection. Perfect for cert prep.

---

## Why

I studied for the AWS SAA-C03 exam with it, and I wanted to actually use the services instead of just reading about them. LocalStack emulates a ton of AWS services locally: S3, Lambda, DynamoDB, SQS, IAM, CloudFormation, and more. I can spin up resources, break things, and tear them down without worrying about billing or rate limits.

It also builds real muscle memory with the AWS CLI, which helps for DOP-C02 later too.

---

## Specs

| Item | Value |
|---|---|
| Host | Fedora Server 45, bare metal (`192.168.8.7`) |
| Image | `docker.io/localstack/localstack:3.8` (Community) |
| Endpoint | `http://192.168.8.7:4566` |
| Extra ports | `4510-4559` |
| Data | named volume `localstack_localstack-data` (cache only, see below) |
| Needs | `podman.socket` enabled on the host (for Lambda) |

> On Proxmox this was Docker inside a Debian 12 LXC, created by a `deploy.sh` script that ran `pct create`. That script is gone: on Fedora one compose file does the whole job.

### Services I start

- **S3**: create buckets, upload objects, set policies
- **IAM**: create users, roles, policies
- **Lambda**: deploy and invoke functions
- **DynamoDB**: create tables, run queries
- **SQS / SNS**: message queues and notifications
- **CloudFormation**: deploy stacks from templates
- **CloudWatch**: logs and basic metrics

---

## Files

```
LocalStack/
├── README.md             # this file
├── docker-compose.yaml   # LocalStack + the Podman socket for Lambda
├── example.env           # version, services, region (copy to .env)
└── .gitignore            # keeps the real .env out of git
```

---

## Setup

Do the [host setup](../host/) first.

### 1. Enable the Podman API socket

Lambda runs each function in its own container, so LocalStack needs a Docker-compatible socket. Podman's socket is one:

```sh
sudo systemctl enable --now podman.socket
ls -l /run/podman/podman.sock
```

### 2. Create the `.env`

```sh
cd /opt/homelab-infra/LocalStack
cp example.env .env
vim .env
```

| Variable | Default | What it does |
|---|---|---|
| `LOCALSTACK_VERSION` | `3.8` | Image tag |
| `SERVICES` | `s3,iam,lambda,...` | Which AWS services to start |
| `AWS_DEFAULT_REGION` | `us-east-1` | Default region |
| `LOCALSTACK_AUTH_TOKEN` | empty | Only if a newer version asks for one |

### 3. Start it

```sh
sudo podman-compose up -d
sudo podman-compose ps
```

### 4. Open the port

```sh
sudo firewall-cmd --permanent --add-port=4566/tcp
sudo firewall-cmd --reload
```

### 5. Check it

```sh
curl -s http://localhost:4566/_localstack/health | python3 -m json.tool
```

### 6. Install the AWS CLI on the machine you work from

On the Fedora host:

```sh
sudo dnf install -y awscli2
```

On the Mac: `brew install awscli`.

### 7. Configure dummy credentials

LocalStack doesn't check them, but the CLI needs something set:

```sh
aws configure
# AWS Access Key ID: test
# AWS Secret Access Key: test
# Default region name: us-east-1
# Default output format: json
```

Point the CLI at LocalStack with an alias:

```sh
# Bash (~/.bashrc)
alias awslocal="aws --endpoint-url=http://192.168.8.7:4566"
```

```nu
# Nushell (config.nu)
alias awslocal = aws --endpoint-url=http://192.168.8.7:4566
```

> From outside the house it's the same address, because the [Tailscale subnet router](../Tailscale/) routes `192.168.8.0/24`.

---

## Testing it out

```sh
# create a bucket
awslocal s3 mb s3://my-test-bucket

# upload a file
echo "hello from localstack" > test.txt
awslocal s3 cp test.txt s3://my-test-bucket/

# list and download it back
awslocal s3 ls s3://my-test-bucket/
awslocal s3 cp s3://my-test-bucket/test.txt downloaded.txt

# a DynamoDB table
awslocal dynamodb create-table --table-name Users --attribute-definitions AttributeName=UserId,AttributeType=S --key-schema AttributeName=UserId,KeyType=HASH --billing-mode PAY_PER_REQUEST
awslocal dynamodb list-tables

# IAM user and SQS queue
awslocal iam create-user --user-name testuser
awslocal sqs create-queue --queue-name my-queue
```

> LocalStack Community is **ephemeral**: buckets, tables and queues are wiped when the container restarts. That's fine for cert prep, since you practice creating everything from scratch. The volume only keeps LocalStack's cache.

---

## Updating

```sh
cd /opt/homelab-infra/LocalStack
sudo podman-compose pull
sudo podman-compose up -d
```

To move to a newer version, change `LOCALSTACK_VERSION` in `.env`, then pull and up again. Read LocalStack's release notes first: newer releases may need `LOCALSTACK_AUTH_TOKEN`.

---

## Backup

Nothing important to back up (it's ephemeral). Keep your CloudFormation templates and scripts in git instead.

---

## Useful commands

```sh
# status and which services are running
curl -s http://localhost:4566/_localstack/health | python3 -m json.tool

# logs
sudo podman logs -f localstack

# restart (wipes all resources)
sudo podman-compose restart

# stop / start
sudo podman-compose down
sudo podman-compose up -d
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Lambda fails with a Docker socket error | `sudo systemctl enable --now podman.socket`, then `sudo podman-compose up -d` again |
| `permission denied` on `/var/run/docker.sock` | Keep `security_opt: label=disable` in the compose file (SELinux) |
| Can't reach `:4566` from another device | `sudo firewall-cmd --permanent --add-port=4566/tcp` then `--reload` |
| A newer version asks for a license or token | Set `LOCALSTACK_AUTH_TOKEN` in `.env`, or stay on `3.8` |

---

## References

- [LocalStack documentation](https://docs.localstack.cloud/)
- [LocalStack GitHub](https://github.com/localstack/localstack)
- [AWS CLI command reference](https://docs.aws.amazon.com/cli/latest/)
- [Podman socket (Docker API)](https://docs.podman.io/en/latest/markdown/podman-system-service.1.html)
