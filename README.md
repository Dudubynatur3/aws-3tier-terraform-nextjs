# Project Gemini: High-Availability 3-Tier System

This repository contains the infrastructure and deployment configurations for a high-availability 3-tier Book Review Application on AWS. The architecture leverages Terraform for infrastructure provisioning, ensuring a robust and scalable environment for the full-stack application.

The **Book Review App** consists of:
- **Web Tier**: Next.js frontend, served via Nginx on Ubuntu instances in public subnets, behind a Public Application Load Balancer (ALB).
- **App Tier**: Node.js/Express backend, running on Ubuntu instances in private subnets, behind an Internal Application Load Balancer (ALB).
- **Database Tier**: RDS MySQL 8.0 with Multi-AZ deployment and a Read Replica in isolated private subnets.

The data flow is as follows:
`Internet → Public ALB:80 → Web EC2 (Nginx → Next.js:3000) → Internal ALB:3001 → App EC2 (Node.js:3001) → RDS MySQL:3306`

## Architecture

The application is deployed across three tiers: Web, Application, and Database, distributed across multiple Availability Zones for high availability and fault tolerance in the `eu-north-1` (Stockholm) region.

![Topology](ASSETS/vpc%20topography%201.PNG)
*Note: The architecture diagram uses 'vpc topography 1.PNG' from the ASSETS folder. It depicts the overall VPC structure including public, private, and database subnets.*

### Detailed Architecture Overview:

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

### Key Architectural Highlights:
- **Multi-AZ RDS:** The database tier utilizes Amazon RDS for MySQL 8.0 with Multi-AZ deployment for enhanced availability and data durability. This includes a primary instance and a read replica, ensuring high resilience and performance.
- **Next.js Reverse Proxy Fix:** The web tier's Nginx configuration includes a reverse proxy setup to correctly route incoming HTTP traffic on port 80 to the Next.js frontend application, which runs on port 3000 on the EC2 instances. This setup ensures proper client-side routing and asset delivery.
- **Dynamic Health-Check Injection:** Both Public and Internal Application Load Balancers are configured with dynamic health checks. These checks actively monitor the health of instances in their respective target groups (Web and App tiers), ensuring that traffic is only routed to healthy and responsive targets, thus improving application reliability.

## Deployment Overview

The infrastructure is provisioned using Terraform, followed by application deployment on the EC2 instances.

### Pre-Flight Checklist:
- Confirm AWS credentials configured for `eu-north-1`.
- Ensure an SSH key pair (`gemini-keypair`) exists in the region.
- Terraform is installed and configured.

### Web Tier Deployment:
1.  SSH into Web EC2 instances using the configured key pair.
2.  Clone the Book Review App frontend repository.
3.  Install Node.js dependencies and PM2.
4.  Configure `nginx` as a reverse proxy for the Next.js app (running on port 3000).
5.  Build the Next.js application.
6.  Start the Next.js app using PM2 for process management and automatic restarts.

### App Tier Deployment:
1.  Copy the SSH key to a Web EC2 instance (bastion).
2.  SSH from the Web EC2 (bastion) into the private App EC2 instances.
3.  Clone the Book Review App backend repository.
4.  Install Node.js dependencies and PM2, along with `mysql-client`.
5.  Configure environment variables with the RDS endpoint and other necessary details.
6.  Test database connectivity.
7.  Create the database if it doesn't exist.
8.  Start the Node.js backend using PM2.

## End-to-End Testing

After deployment, the application can be tested:
-   **Public ALB**: Access the application via the Public ALB DNS to verify the frontend loads correctly.
-   **App Functionality**: Confirm that books are displayed, details and reviews can be viewed, new users can register and log in, and reviews can be submitted, ensuring the full application flow is functional.

## Troubleshooting Common Issues

![Health](ASSETS/app%20target%20group%20health.PNG)

Common issues and their resolutions:
-   **502 Bad Gateway**: Often indicates issues with the Next.js application or Nginx proxy on Web EC2s. Check PM2 status and Nginx configuration.
-   **Cannot connect to DB**: Verify the RDS endpoint and security group rules. Ensure the endpoint does not include the port suffix.
-   **Backend not responding**: Check PM2 status and port 3001 on App EC2s.
-   **CORS errors**: Ensure `ALLOWED_ORIGINS` in the backend's `.env` file matches the Public ALB DNS exactly.
-   **Target unhealthy**: Wait a few minutes for applications to start or check PM2 status on EC2s.
-   **SSH timeout to App EC2**: Confirm SSH is performed via a Web EC2 bastion.

## Estimated Daily Cost

Running the full infrastructure in `eu-north-1` incurs an estimated daily cost of **~$7–8**. This includes:

| Resource | ~Daily |
|----------|--------|
| 4x t3.small EC2 | ~$3.84 |
| NAT Gateway | ~$1.20 |
| RDS Multi-AZ db.t3.micro | ~$0.96 |
| RDS Read Replica | ~$0.48 |
| 2x ALBs | ~$0.96 |
| **Total** | **~$7–8/day** |

## Destroying the Infrastructure

To tear down all provisioned AWS resources, navigate to the `terraform/` directory and run:

```bash
terraform destroy -auto-approve
```
