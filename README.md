# HW9: AWS Infrastructure with Packer, Terraform, Prometheus & Grafana

**Manmohan Sharma** | March 2026

## Overview

This project extends HW8's AWS infrastructure by adding a **Prometheus + Grafana monitoring stack**. It deploys:

- **Custom AMI** — Amazon Linux 2023 + Docker + Prometheus Node Exporter (via Packer)
- **VPC** — Public/private subnets, NAT Gateway, bastion host
- **6 Private EC2 Instances** — Running node_exporter for metric collection
- **1 Monitoring EC2 Instance** — Running Prometheus + Grafana via Docker containers
- **Pre-built Grafana Dashboard** — CPU and memory utilization per instance (auto-provisioned)

## Architecture

```
Internet
  |
  v
+------------------------- VPC (10.0.0.0/16) --------------------------+
|                                                                       |
|  +--- Public Subnet ----+          +--- Public Subnet ----+          |
|  |  Bastion Host         |          |                      |          |
|  |  (SSH from your IP)   |          |                      |          |
|  +-----------+-----------+          +----------------------+          |
|              | SSH                                                     |
|  +-----------v---------------------------------------------------+    |
|  |                    Private Subnets                             |    |
|  |                                                                |    |
|  |  +--------------+  +--------------+  +--------------+         |    |
|  |  | Instance 1   |  | Instance 2   |  | Instance 3   |         |    |
|  |  | :9100        |  | :9100        |  | :9100        |         |    |
|  |  +--------------+  +--------------+  +--------------+         |    |
|  |  +--------------+  +--------------+  +--------------+         |    |
|  |  | Instance 4   |  | Instance 5   |  | Instance 6   |         |    |
|  |  | :9100        |  | :9100        |  | :9100        |         |    |
|  |  +--------------+  +--------------+  +--------------+         |    |
|  |                          ^ scrape :9100                        |    |
|  |  +-------------------------------------------------------+   |    |
|  |  |            Monitoring Server                            |   |    |
|  |  |  Prometheus :9090      |      Grafana :3000             |   |    |
|  |  |  (Docker container)    |      (Docker container)        |   |    |
|  |  +-------------------------------------------------------+   |    |
|  +----------------------------------------------------------------+    |
|                                                                       |
|  NAT Gateway -> Internet (outbound for private subnets)               |
+-----------------------------------------------------------------------+
```

**Region:** us-west-2 | **Instance Type:** t3.micro

## What Gets Created

| Resource | Details |
|----------|---------|
| **Custom AMI** | Amazon Linux 2023 + Docker + Node Exporter (via Packer) |
| **VPC** | `10.0.0.0/16` with DNS support |
| **Public Subnets** | 2 subnets (`10.0.1.0/24`, `10.0.2.0/24`) |
| **Private Subnets** | 2 subnets (`10.0.10.0/24`, `10.0.11.0/24`) |
| **Internet Gateway** | Public subnet internet access |
| **NAT Gateway** | Private subnet outbound internet |
| **Bastion Host** | 1x `t3.micro` in public subnet (SSH from your IP only) |
| **Private Instances** | 6x `t3.micro` in private subnets with node_exporter |
| **Monitoring Server** | 1x `t3.micro` in private subnet with Prometheus + Grafana |
| **Security Groups** | Bastion SG, Private SG (port 22 + 9100), Monitoring SG (22 + 9090 + 3000) |

## Prerequisites

- AWS CLI configured with profile `account2`
- [Packer](https://developer.hashicorp.com/packer/install) >= 1.9
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.0
- SSH key pair at `~/.ssh/id_ed25519_github` and `~/.ssh/id_ed25519_github.pub`

### Install Packer & Terraform (macOS)

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/packer
brew install hashicorp/tap/terraform
```

## Step 1: Build the Custom AMI with Packer

```bash
cd packer

# Initialize Packer plugins
packer init ami.pkr.hcl

# Build the AMI (includes Docker + Node Exporter)
packer build ami.pkr.hcl
```

After the build completes, Packer outputs the AMI ID. Copy it for the next step.

## Step 2: Configure Terraform Variables

Edit `terraform/terraform.tfvars`:

```hcl
custom_ami_id = "ami-YOUR_NEW_AMI_ID"    # From Packer output
my_ip         = "YOUR_PUBLIC_IP"          # curl -s ifconfig.me
```

## Step 3: Deploy Infrastructure with Terraform

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

Type `yes` to approve. Terraform creates all resources and outputs:
- `bastion_public_ip` — Public IP of the bastion host
- `private_instance_ips` — Private IPs of the 6 EC2 instances
- `monitoring_private_ip` — Private IP of the monitoring server

**Wait 2-3 minutes** after apply for the monitoring server to pull Docker images and start Prometheus + Grafana.

## Step 4: Verify Monitoring Stack

```bash
# SSH to bastion with agent forwarding
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/id_ed25519_github
ssh -A -i ~/.ssh/id_ed25519_github ec2-user@<BASTION_PUBLIC_IP>

# From bastion, hop to monitoring server
ssh ec2-user@<MONITORING_PRIVATE_IP>

# Verify containers are running
docker ps
```

You should see two containers: `prometheus` and `grafana`.

## Step 5: Access Prometheus & Grafana via SSH Tunnel

Since the monitoring server is in a private subnet, use SSH tunneling through the bastion.

### Set Up the Tunnel

Run this on your **local machine** (keep it open):

```bash
ssh -i ~/.ssh/id_ed25519_github \
    -L 9090:<MONITORING_PRIVATE_IP>:9090 \
    -L 3000:<MONITORING_PRIVATE_IP>:3000 \
    -J ec2-user@<BASTION_PUBLIC_IP> \
    ec2-user@<MONITORING_PRIVATE_IP>
```

This maps:
- `localhost:9090` -> Prometheus
- `localhost:3000` -> Grafana

### View Prometheus

1. Open [http://localhost:9090](http://localhost:9090)
2. Go to **Status -> Targets** to verify all 7 node_exporter targets show as **UP**
3. Try a sample query: `node_memory_MemAvailable_bytes`

### View Grafana Dashboard

1. Open [http://localhost:3000](http://localhost:3000)
2. Login: **admin** / **admin** (skip password change or set a new one)
3. Go to **Dashboards -> EC2 Instance Metrics**
4. You will see four panels:
   - **CPU Utilization per Instance** — time series line chart
   - **Memory Utilization per Instance** — time series line chart
   - **CPU Usage Gauge** — per-instance gauge with green/yellow/red thresholds
   - **Memory Usage Gauge** — per-instance gauge with green/yellow/red thresholds

Metrics begin appearing within 1-2 minutes of the monitoring stack starting.

## Screenshots

### Terraform Creating Resources
![Terraform Creating Resources](screenshots/01-terraform-creating-resources.png)

### Terraform Plan Details
![Terraform Plan Details](screenshots/02-terraform-plan-details.png)

### Terraform Apply Complete — All IPs Output
![Terraform Apply Complete](screenshots/03-terraform-apply-complete.png)

### SSH Tunnel to Monitoring Server + Docker Containers Running
![SSH Tunnel and Docker PS](screenshots/04-ssh-tunnel-docker-ps.png)

### Prometheus Targets — All 6 Node Exporters UP
![Prometheus Targets](screenshots/05-prometheus-targets.png)

### Grafana Dashboard — CPU & Memory Utilization per Instance
![Grafana Dashboard](screenshots/06-grafana-dashboard.png)

### AWS EC2 Console — All Instances Running
![AWS EC2 Instances](screenshots/07-aws-ec2-instances.png)

## Cleanup

```bash
cd terraform
terraform destroy
```

Then optionally deregister the Packer AMI:
```bash
aws ec2 deregister-image --image-id ami-YOUR_AMI_ID --profile account2 --region us-west-2
```

## Project Structure

```
hw9/
├── packer/
│   ├── ami.pkr.hcl                          # Packer AMI template
│   └── scripts/
│       └── setup.sh                         # Docker + Node Exporter install
├── terraform/
│   ├── main.tf                              # Root module
│   ├── variables.tf                         # Input variables
│   ├── outputs.tf                           # Output values
│   ├── terraform.tfvars                     # Variable values (edit before deploy)
│   └── modules/
│       ├── vpc/                             # VPC + Internet Gateway
│       ├── subnets/                         # Public + Private subnets
│       ├── routing/                         # NAT Gateway + Route Tables
│       ├── security-groups/                 # Bastion, Private, Monitoring SGs
│       ├── bastion/                         # Bastion host (public subnet)
│       ├── ec2-private/                     # 6 private instances
│       └── monitoring/                      # Prometheus + Grafana server
│           ├── main.tf                      # EC2 instance definition
│           ├── variables.tf                 # Module inputs
│           ├── outputs.tf                   # Module outputs
│           └── user_data.sh.tpl             # Bootstrap: Prometheus + Grafana setup
├── screenshots/                             # Deployment screenshots
├── .gitignore
└── README.md
```

## Repo

[https://github.com/manmohan659/hw9](https://github.com/manmohan659/hw9)
