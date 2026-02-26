# Project Gemini: High-Availability 3-Tier System

This repository contains the infrastructure and deployment configurations for a high-availability 3-tier Book Review Application on AWS. The architecture leverages Terraform for infrastructure provisioning, ensuring a robust and scalable environment.

## Architecture

The application is deployed across three tiers: Web, Application, and Database, distributed across multiple Availability Zones for high availability.

![Topology](ASSETS/vpc%20topography%201.PNG)
*Note: The architecture diagram uses 'vpc topography 1.PNG' from the ASSETS folder.*

### Key Architectural Highlights:
- **Multi-AZ RDS:** The database tier utilizes Amazon RDS for MySQL with Multi-AZ deployment for enhanced availability and data durability. This includes a primary instance and a read replica.
- **Next.js Reverse Proxy Fix:** The web tier's Nginx configuration includes a reverse proxy setup to correctly route traffic to the Next.js frontend application running on port 3000.
- **Dynamic Health-Check Injection:** Load balancers are configured with dynamic health checks to monitor the health of instances in both the web and application tiers, ensuring traffic is only routed to healthy targets.

## Troubleshooting

The system is designed with health checks to ensure continuous operation.

![Health](ASSETS/app%20target%20group%20health.PNG)

## Results

Successful deployment and network hop check confirm the connectivity and functionality of the 3-tier architecture.

![Success](ASSETS/network-hop-check.png)

## Deployment Notes

- **RDS Password:** The RDS database password is securely managed via Terraform variables, ensuring it is not hardcoded in the repository.
- **Shebang:** Shell scripts used for EC2 user data and application deployment include appropriate shebangs (e.g., `#!/bin/bash`) for correct execution.
- **Next.js Proxy Fixes:** Nginx is configured on the Web EC2 instances to act as a reverse proxy, directing external HTTP requests to the Next.js application running on `localhost:3000`. This ensures proper routing and access to the frontend.
