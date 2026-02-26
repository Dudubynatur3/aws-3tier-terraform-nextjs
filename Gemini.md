# 🏗️ Project Gemini — Book Review App — AWS 3-Tier Architecture
> **Region:** `eu-north-1` (Stockholm) | **App:** Book Review App | **Repo:** github.com/pravinmishraaws/book-review-app

---

## 🤖 GEMINI CLI — MASTER PROMPT
> Start Gemini CLI in the same folder as this file, then paste this entire prompt:

```
Read this entire gemini.md file carefully. Then execute the following in sequence without stopping or asking questions:

PHASE 1 — INFRASTRUCTURE
1. Create a folder called "gemini-infra"
2. Inside gemini-infra, create all Terraform files exactly as written in the TERRAFORM FILES section of this document
3. Run on Windows PowerShell — each command separately:
   - cd gemini-infra
   - $env:TF_VAR_db_password="GeminiDB@2024!"
   - terraform init
   - terraform plan
   - terraform apply -auto-approve
4. Save all terraform output values

PHASE 2 — APP DEPLOYMENT (run after infrastructure is ready)
5. SSH into both Web EC2s and deploy the frontend (commands in WEB TIER DEPLOYMENT section)
6. SSH into both App EC2s and deploy the backend (commands in APP TIER DEPLOYMENT section)
7. Test the Public ALB DNS in a curl request and confirm 200 OK

Report all outputs, any errors, and fixes applied at each step.
Do not stop. If a step fails, fix it and continue.
```

---

## 📌 What This Project Deploys

The **Book Review App** — a real full-stack application:

- **Web Tier** — Next.js frontend (Ubuntu + Nginx, port 80) in public subnets behind a **Public ALB**
- **App Tier** — Node.js/Express backend (port 3001) in private subnets behind an **Internal ALB**
- **Database Tier** — RDS MySQL 8.0 with **Multi-AZ + Read Replica** in private subnets

```
Internet → Public ALB:80 → Web EC2 (Nginx → Next.js:3000) → Internal ALB:3001 → App EC2 (Node.js:3001) → RDS MySQL:3306
```

---

## 🗂️ Architecture

```
                        eu-north-1
┌─────────────────────────────────────────────────────────────┐
│  VPC 10.0.0.0/16  |  DNS enabled                           │
│  [Internet Gateway]                                         │
│                                                             │
│  PUBLIC SUBNETS                                             │
│  web-subnet-1: 10.0.1.0/24 (AZ-a)                         │
│  web-subnet-2: 10.0.2.0/24 (AZ-b)                         │
│  ┌──────────────────────────────────────────────┐           │
│  │  Public ALB → Web EC2 x2                    │           │
│  │  Ubuntu 22.04 | Nginx → Next.js port 3000   │           │
│  └──────────────────────────────────────────────┘           │
│            ↓ NAT Gateway (outbound for private EC2s)        │
│  PRIVATE SUBNETS                                            │
│  app-subnet-1: 10.0.3.0/24 (AZ-a)                         │
│  app-subnet-2: 10.0.4.0/24 (AZ-b)                         │
│  ┌──────────────────────────────────────────────┐           │
│  │  Internal ALB → App EC2 x2                  │           │
│  │  Ubuntu 22.04 | Node.js/Express port 3001   │           │
│  └──────────────────────────────────────────────┘           │
│                                                             │
│  DB SUBNETS (isolated — no internet)                       │
│  db-subnet-1: 10.0.5.0/24 (AZ-a)                          │
│  db-subnet-2: 10.0.6.0/24 (AZ-b)                          │
│  ┌──────────────────────────────────────────────┐           │
│  │  RDS MySQL 8.0 Primary (Multi-AZ)           │           │
│  │  RDS MySQL 8.0 Read Replica                 │           │
│  └──────────────────────────────────────────────┘           │
└─────────────────────────────────────────────────────────────┘
```

---

## ⏱️ Timing

| Phase | Time |
|-------|------|
| Terraform infrastructure | ~40–55 min |
| App deployment on EC2s | ~15–20 min |
| **Total** | **~60–75 min** |

RDS Multi-AZ is always the longest step (~20–25 min).

---

## ✅ Pre-Flight Checklist

```powershell
# 1. Confirm AWS credentials configured for eu-north-1
aws configure
# Region: eu-north-1

# 2. Confirm key pair exists
aws ec2 describe-key-pairs --region eu-north-1

# 3. Set DB password (PowerShell syntax)
$env:TF_VAR_db_password="GeminiDB@2024!"

# 4. Confirm Terraform installed
terraform --version
```

---

## 📁 FILE: main.tf

```hcl
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}
```

---

## 📁 FILE: variables.tf

```hcl
variable "aws_region" {
  default = "eu-north-1"
}

variable "project_name" {
  default = "gemini"
}

variable "vpc_cidr" {
  default = "10.0.0.0/16"
}

variable "availability_zones" {
  type    = list(string)
  default = ["eu-north-1a", "eu-north-1b"]
}

variable "web_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "app_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.3.0/24", "10.0.4.0/24"]
}

variable "db_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.5.0/24", "10.0.6.0/24"]
}

variable "instance_type" {
  default = "t3.small"
}

variable "key_pair_name" {
  default = "gemini-keypair"
}

variable "db_name" {
  default = "book_review_db"
}

variable "db_username" {
  default = "admin"
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "db_instance_class" {
  default = "db.t3.micro"
}
```

---

## 📁 FILE: vpc.tf

```hcl
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = { Name = "${var.project_name}-vpc" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.project_name}-igw" }
}

resource "aws_subnet" "web" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.web_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true
  tags = { Name = "${var.project_name}-web-subnet-${count.index + 1}" }
}

resource "aws_subnet" "app" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.app_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]
  tags = { Name = "${var.project_name}-app-subnet-${count.index + 1}" }
}

resource "aws_subnet" "db" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.db_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]
  tags = { Name = "${var.project_name}-db-subnet-${count.index + 1}" }
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${var.project_name}-nat-eip" }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.web[0].id
  tags          = { Name = "${var.project_name}-nat-gw" }
  depends_on    = [aws_internet_gateway.igw]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "${var.project_name}-public-rt" }
}

resource "aws_route_table_association" "web" {
  count          = 2
  subnet_id      = aws_subnet.web[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }
  tags = { Name = "${var.project_name}-private-rt" }
}

resource "aws_route_table_association" "app" {
  count          = 2
  subnet_id      = aws_subnet.app[count.index].id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table" "db" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.project_name}-db-rt" }
}

resource "aws_route_table_association" "db" {
  count          = 2
  subnet_id      = aws_subnet.db[count.index].id
  route_table_id = aws_route_table.db.id
}
```

---

## 📁 FILE: security_groups.tf

```hcl
resource "aws_security_group" "public_alb" {
  name        = "${var.project_name}-public-alb-sg"
  description = "Allow HTTP from internet"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project_name}-public-alb-sg" }
}

resource "aws_security_group" "web" {
  name        = "${var.project_name}-web-sg"
  description = "Allow HTTP from Public ALB only"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.public_alb.id]
  }
  # Allow SSH for app deployment
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project_name}-web-sg" }
}

resource "aws_security_group" "internal_alb" {
  name        = "${var.project_name}-internal-alb-sg"
  description = "Allow from Web Tier"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port       = 3001
    to_port         = 3001
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project_name}-internal-alb-sg" }
}

resource "aws_security_group" "app" {
  name        = "${var.project_name}-app-sg"
  description = "Allow port 3001 from Internal ALB only"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port       = 3001
    to_port         = 3001
    protocol        = "tcp"
    security_groups = [aws_security_group.internal_alb.id]
  }
  # Allow SSH from web tier (bastion pattern)
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project_name}-app-sg" }
}

resource "aws_security_group" "db" {
  name        = "${var.project_name}-db-sg"
  description = "Allow MySQL from App Tier only"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project_name}-db-sg" }
}
```

---

## 📁 FILE: alb.tf

```hcl
resource "aws_lb" "public" {
  name               = "${var.project_name}-public-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.public_alb.id]
  subnets            = aws_subnet.web[*].id
  tags               = { Name = "${var.project_name}-public-alb" }
}

resource "aws_lb_target_group" "web" {
  name     = "${var.project_name}-web-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id
  health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
    matcher             = "200-399"
  }
  tags = { Name = "${var.project_name}-web-tg" }
}

resource "aws_lb_listener" "public_http" {
  load_balancer_arn = aws_lb.public.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}

resource "aws_lb" "internal" {
  name               = "${var.project_name}-internal-alb"
  internal           = true
  load_balancer_type = "application"
  security_groups    = [aws_security_group.internal_alb.id]
  subnets            = aws_subnet.app[*].id
  tags               = { Name = "${var.project_name}-internal-alb" }
}

resource "aws_lb_target_group" "app" {
  name     = "${var.project_name}-app-tg"
  port     = 3001
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id
  health_check {
    path                = "/health"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
    matcher             = "200"
  }
  tags = { Name = "${var.project_name}-app-tg" }
}

resource "aws_lb_listener" "internal_http" {
  load_balancer_arn = aws_lb.internal.arn
  port              = 3001
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}
```

---

## 📁 FILE: ec2.tf

```hcl
# Dynamic AMI — latest Ubuntu 22.04 LTS for any region
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical (Ubuntu official)
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ── WEB TIER ──────────────────────────────────────────────────
resource "aws_instance" "web" {
  count                  = 2
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.web[count.index].id
  vpc_security_group_ids = [aws_security_group.web.id]
  key_name               = var.key_pair_name

  user_data = base64encode(<<-EOF
    #!/bin/bash
    set -e
    apt update -y
    apt install -y nginx git curl

    # Install Node.js 20.x
    curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
    apt install -y nodejs
    npm install -g pm2

    # Nginx config — proxy to Next.js on port 3000
    cat > /etc/nginx/sites-available/default << 'NGINXEOF'
server {
    listen 80;
    server_name _;
    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_cache_bypass $http_upgrade;
    }
}
NGINXEOF
    nginx -t && systemctl restart nginx
    systemctl enable nginx

    # Signal that base setup is complete
    echo "WEB_BASE_READY" > /tmp/setup_status.txt
  EOF
  )

  tags = { Name = "${var.project_name}-web-ec2-${count.index + 1}" }
}

resource "aws_lb_target_group_attachment" "web" {
  count            = 2
  target_group_arn = aws_lb_target_group.web.arn
  target_id        = aws_instance.web[count.index].id
  port             = 80
}

# ── APP TIER ──────────────────────────────────────────────────
resource "aws_instance" "app" {
  count                  = 2
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.app[count.index].id
  vpc_security_group_ids = [aws_security_group.app.id]
  key_name               = var.key_pair_name

  user_data = base64encode(<<-EOF
    #!/bin/bash
    set -e
    apt update -y
    apt install -y git curl mysql-client

    # Install Node.js 20.x
    curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
    apt install -y nodejs
    npm install -g pm2

    # Signal that base setup is complete
    echo "APP_BASE_READY" > /tmp/setup_status.txt
  EOF
  )

  tags = { Name = "${var.project_name}-app-ec2-${count.index + 1}" }
}

resource "aws_lb_target_group_attachment" "app" {
  count            = 2
  target_group_arn = aws_lb_target_group.app.arn
  target_id        = aws_instance.app[count.index].id
  port             = 3001
}
```

---

## 📁 FILE: rds.tf

```hcl
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-db-subnet-group"
  subnet_ids = aws_subnet.db[*].id
  tags       = { Name = "${var.project_name}-db-subnet-group" }
}

resource "aws_db_instance" "primary" {
  identifier              = "${var.project_name}-mysql-primary"
  engine                  = "mysql"
  engine_version          = "8.0"
  instance_class          = var.db_instance_class
  allocated_storage       = 20
  max_allocated_storage   = 100
  storage_type            = "gp2"
  storage_encrypted       = true

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]

  multi_az            = true
  publicly_accessible = false
  skip_final_snapshot = true
  deletion_protection = false

  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:05:00-sun:06:00"

  tags = { Name = "${var.project_name}-mysql-primary" }
}

resource "aws_db_instance" "replica" {
  identifier          = "${var.project_name}-mysql-replica"
  instance_class      = var.db_instance_class
  replicate_source_db = aws_db_instance.primary.identifier

  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false
  skip_final_snapshot    = true
  storage_encrypted      = true
  availability_zone      = var.availability_zones[1]

  tags = { Name = "${var.project_name}-mysql-replica" }
}
```

---

## 📁 FILE: outputs.tf

```hcl
output "public_alb_dns" {
  value = aws_lb.public.dns_name
}

output "internal_alb_dns" {
  value = aws_lb.internal.dns_name
}

output "rds_primary_endpoint" {
  value = aws_db_instance.primary.endpoint
}

output "rds_replica_endpoint" {
  value = aws_db_instance.replica.endpoint
}

output "web_ec2_public_ips" {
  value = aws_instance.web[*].public_ip
}

output "app_ec2_private_ips" {
  value = aws_instance.app[*].private_ip
}

output "vpc_id" {
  value = aws_vpc.main.id
}
```

---

## 📁 FILE: terraform.tfvars

```hcl
aws_region         = "eu-north-1"
project_name       = "gemini"
availability_zones = ["eu-north-1a", "eu-north-1b"]
vpc_cidr           = "10.0.0.0/16"
web_subnet_cidrs   = ["10.0.1.0/24", "10.0.2.0/24"]
app_subnet_cidrs   = ["10.0.3.0/24", "10.0.4.0/24"]
db_subnet_cidrs    = ["10.0.5.0/24", "10.0.6.0/24"]
instance_type      = "t3.small"
key_pair_name      = "gemini-keypair"
db_name            = "book_review_db"
db_username        = "admin"
db_instance_class  = "db.t3.micro"
# db_password set via: $env:TF_VAR_db_password="GeminiDB@2024!"
```

---

## 🖥️ WEB TIER DEPLOYMENT
> Run these commands on BOTH web EC2s after Terraform apply completes.
> Replace WEB_EC2_PUBLIC_IP with the actual IP from terraform output.

```bash
# SSH into Web EC2
ssh -i gemini-keypair.pem ubuntu@WEB_EC2_PUBLIC_IP

# Clone the Book Review App
cd /home/ubuntu
git clone https://github.com/pravinmishraaws/book-review-app.git
cd book-review-app/frontend

# Install dependencies
npm install

# Create environment file — replace INTERNAL_ALB_DNS with actual value from terraform output
cat > .env.local << 'EOF'
NEXT_PUBLIC_API_URL=http://INTERNAL_ALB_DNS:3001
EOF

# Build the production app
npm run build

# Start with PM2
pm2 start npm --name "book-review-frontend" -- start
pm2 startup
pm2 save

# Verify Nginx is running and proxying correctly
sudo nginx -t
sudo systemctl status nginx

# Test locally
curl http://localhost:3000
curl http://localhost:80
```

---

## ⚙️ APP TIER DEPLOYMENT
> Run these commands on BOTH app EC2s.
> App EC2s are in private subnets — SSH via Web EC2 as bastion.

```bash
# Step 1 — Copy PEM key to Web EC2 (run from your local machine)
scp -i gemini-keypair.pem gemini-keypair.pem ubuntu@WEB_EC2_PUBLIC_IP:/home/ubuntu/

# Step 2 — SSH into Web EC2
ssh -i gemini-keypair.pem ubuntu@WEB_EC2_PUBLIC_IP

# Step 3 — From Web EC2, SSH into App EC2
chmod 400 /home/ubuntu/gemini-keypair.pem
ssh -i /home/ubuntu/gemini-keypair.pem ubuntu@APP_EC2_PRIVATE_IP

# Step 4 — On App EC2: clone and configure backend
cd /home/ubuntu
git clone https://github.com/pravinmishraaws/book-review-app.git
cd book-review-app/backend

# Install dependencies
npm install

# Create environment file — replace values with your actual RDS endpoint
cat > .env << 'EOF'
DB_HOST=RDS_PRIMARY_ENDPOINT_WITHOUT_PORT
DB_USER=admin
DB_PASS=GeminiDB@2024!
DB_NAME=book_review_db
DB_DIALECT=mysql
JWT_SECRET=gemini-jwt-secret-2024
ALLOWED_ORIGINS=http://PUBLIC_ALB_DNS
EOF

# Test DB connection before starting
mysql -h RDS_PRIMARY_ENDPOINT_WITHOUT_PORT -u admin -pGeminiDB@2024! -e "SHOW DATABASES;"

# If DB connection works, create the database
mysql -h RDS_PRIMARY_ENDPOINT_WITHOUT_PORT -u admin -pGeminiDB@2024! -e "CREATE DATABASE IF NOT EXISTS book_review_db;"

# Start the backend with PM2
pm2 start src/server.js --name "book-review-backend"
pm2 startup
pm2 save

# Verify it's running on port 3001
curl http://localhost:3001/health
curl http://localhost:3001/api/books
```

---

## 🧪 END-TO-END TEST

```bash
# From your local machine — test Public ALB
curl -I http://PUBLIC_ALB_DNS
# Expected: HTTP/1.1 200 OK

# Test the Book Review App in browser
# Open: http://PUBLIC_ALB_DNS
# You should see: Book Review App homepage with list of books

# Verify the full flow works:
# 1. Homepage loads books ✅
# 2. Click a book → see details and reviews ✅
# 3. Register a new user ✅
# 4. Login → submit a review ✅
```

---

## ⚠️ Error Reference

| Error | Cause | Fix |
|-------|-------|-----|
| 502 Bad Gateway | Next.js not started or Nginx not proxying | Check `pm2 status` and `nginx -t` on web EC2 |
| Cannot connect to DB | Wrong RDS endpoint or SG rule | Verify endpoint has no `:3306` suffix in DB_HOST. Test with mysql client |
| Backend not responding | Port 3001 not listening | Check `pm2 status` and `curl localhost:3001/health` on app EC2 |
| CORS error in browser | ALLOWED_ORIGINS wrong | Update .env with exact Public ALB DNS (no trailing slash) |
| Target unhealthy | App not started yet | Wait 5 min, check pm2 status on EC2 |
| SSH timeout to App EC2 | App EC2 in private subnet | Must SSH via Web EC2 as bastion first |
| `&&` not valid | Windows PowerShell | Run each command separately |

---

## 💰 Cost (eu-north-1 while running)

| Resource | ~Daily |
|----------|--------|
| 4x t3.small EC2 | ~$3.84 |
| NAT Gateway | ~$1.20 |
| RDS Multi-AZ db.t3.micro | ~$0.96 |
| RDS Read Replica | ~$0.48 |
| 2x ALBs | ~$0.96 |
| **Total** | **~$7–8/day** |

---

## 🧹 Destroy When Done

```powershell
cd gemini-infra
terraform destroy -auto-approve
```

---

## 📚 MANUAL STEP-BY-STEP (For Teaching Mentees)

### ORDER TO FOLLOW IN AWS CONSOLE:

**1. VPC**
- VPC → Create VPC → VPC only → CIDR: 10.0.0.0/16 → Enable DNS resolution + DNS hostnames

**2. Subnets (create all 6)**
- web-subnet-1: 10.0.1.0/24, eu-north-1a, enable auto-assign public IP
- web-subnet-2: 10.0.2.0/24, eu-north-1b, enable auto-assign public IP
- app-subnet-1: 10.0.3.0/24, eu-north-1a
- app-subnet-2: 10.0.4.0/24, eu-north-1b
- db-subnet-1:  10.0.5.0/24, eu-north-1a
- db-subnet-2:  10.0.6.0/24, eu-north-1b

**3. Internet Gateway**
- Create → attach to VPC

**4. NAT Gateway**
- Create in web-subnet-1 → Allocate Elastic IP → wait for Available

**5. Route Tables**
- public-rt: route 0.0.0.0/0 → IGW → associate web-subnet-1, web-subnet-2
- private-rt: route 0.0.0.0/0 → NAT GW → associate app-subnet-1, app-subnet-2
- db-rt: no extra routes → associate db-subnet-1, db-subnet-2

**6. Security Groups (in this exact order)**
- public-alb-sg: inbound HTTP:80 from 0.0.0.0/0
- web-sg: inbound HTTP:80 from public-alb-sg + SSH:22 from 0.0.0.0/0
- internal-alb-sg: inbound TCP:3001 from web-sg
- app-sg: inbound TCP:3001 from internal-alb-sg + SSH:22 from web-sg
- db-sg: inbound TCP:3306 from app-sg

**7. Target Groups**
- web-tg: HTTP:80, health check /, matcher 200-399
- app-tg: HTTP:3001, health check /health, matcher 200

**8. Load Balancers**
- public-alb: internet-facing, web subnets, public-alb-sg, listener 80 → web-tg
- internal-alb: internal, app subnets, internal-alb-sg, listener 3001 → app-tg

**9. EC2 Instances**
- web-ec2-1: Ubuntu 22.04, t3.small, web-subnet-1, web-sg, public IP enabled
- web-ec2-2: Ubuntu 22.04, t3.small, web-subnet-2, web-sg, public IP enabled
- app-ec2-1: Ubuntu 22.04, t3.small, app-subnet-1, app-sg, NO public IP
- app-ec2-2: Ubuntu 22.04, t3.small, app-subnet-2, app-sg, NO public IP

**10. Register EC2s in Target Groups**
- web-tg → register web-ec2-1, web-ec2-2 on port 80
- app-tg → register app-ec2-1, app-ec2-2 on port 3001

**11. RDS Subnet Group**
- Name: db-subnet-group → add db-subnet-1 and db-subnet-2

**12. RDS Primary**
- MySQL 8.0, Production template (Multi-AZ), db.t3.micro
- DB name: book_review_db, username: admin
- VPC: your VPC, subnet group: db-subnet-group, SG: db-sg
- Public access: NO

**13. RDS Read Replica**
- Actions → Create read replica → db.t3.micro → eu-north-1b

**14. Deploy App on Web EC2s**
- SSH in → clone repo → npm install → set .env.local → npm run build → pm2 start

**15. Deploy App on App EC2s**
- SSH via Web EC2 bastion → clone repo → npm install → set .env → create DB → pm2 start

**16. Test**
- Browser → http://PUBLIC_ALB_DNS → should show Book Review homepage