# Immutable Web Server on AWS with Packer and Terraform

In this project I created a web application into an Amazon Machine Image (AMI) with **Packer**, then deploy it with **Terraform** behind an elastic IP and a DNS name.

## Why I built this

Installing software by hand on a running server is slow, hard to repeat, and leaves servers that slowly drift apart. I wanted a workflow where a server is never patched in place: every change produces a new image, and the infrastructure is replaced from that image. This is a learning project that runs a single web server, so that each moving part is easy to see and explain.

## Architecture

<img width="2400" height="1280" alt="architecture (1)" src="https://github.com/user-attachments/assets/51a20d22-5c1e-4e29-a5d4-92592837856a" />


## How it works, end to end

1. I run `packer build -var-file="values.pkvars.hcl" .`, which creates a configured, tagged AMI.
2. I run `terraform apply`, which looks up the newest matching AMI.
3. Terraform launches an EC2 instance from it, attaches an Elastic IP and points a DNS record at that IP.
4. For the next release I repeat both steps, and Terraform replaces the instance.

The only link between the two tools is the AMI's name and tags. Packer writes them and Terraform reads them, so I never copy an AMI ID by hand.

## The Packer side

**`plugins.pkr.hcl`** declares the Amazon plugin, which `packer init` downloads. It plays the role that providers play in Terraform.

**`variables.pkr.hcl`** holds the inputs and two locals. AMI names must be unique, so I add a timestamp: `demoapp-prod-<timestamp>`. It has to be a local because a variable default cannot call a function.

**`main.pkr.hcl`** has two blocks:

- `source "amazon-ebs"` describes the temporary build instance: region, size, SSH user, AMI name and tags. A `source_ami_filter` picks the latest Amazon Linux 2023 image published by Amazon, so there is no hard-coded base AMI ID.
- `build` takes that source and runs `setup.sh` on the instance with `sudo`.

**`setup.sh`** does the provisioning:

- It installs Apache and PHP-FPM, and writes a code to display the hostname and a sample text.

## The Terraform side

**`providers.tf`** sets the AWS provider and region.

**`datasource.tf`** reads things that already exist. The AMI lookup is limited to my own account, filtered by the `Project` and `Environment` tags and a name prefix, with `most_recent = true`. The second lookup finds my Route 53 hosted zone.

**`main.tf`** creates four resources:

- **Security group:** HTTP from anywhere, SSH from anywhere and all outbound traffic.
- **EC2 instance:** launched from the looked-up AMI, with `create_before_destroy`.
- **Elastic IP:** keeps the public address the same when the instance is replaced.
- **Route 53 A record:** maps `hostname.domain` to the Elastic IP with a 300 second TTL.

**`outputs.tf`** prints the AMI used, the public IP and the URL.

Terraform works out the creation order from the references between these resources.

## Repository layout

```
.
├── packer/
│   ├── plugins.pkr.hcl     # Amazon plugin
│   ├── variables.pkr.hcl   # variables and locals
│   ├── values.pkrvars.hcl  # values for this environment
│   ├── main.pkr.hcl        # source and build blocks
│   └── setup.sh            # Apache + PHP provisioning
└── terraform/
    ├── providers.tf
    ├── variables.tf
    ├── terraform.tfvars.example
    ├── datasource.tf       # AMI and hosted zone lookups
    ├── main.tf             # security group, EC2, EIP, DNS
    └── outputs.tf
```

## Prerequisites

- An AWS account, with credentials supplied by an IAM role or `aws configure` (never in code)
- Packer and Terraform 1.5 or later
- A default VPC in the region
- An existing EC2 key pair
- A public Route 53 hosted zone for your domain

Install Packer on Linux:

```bash
wget https://releases.hashicorp.com/packer/1.16.3/packer_1.16.3_linux_amd64.zip
unzip packer_1.16.3_linux_amd64.zip
sudo mv packer /usr/local/bin/
packer version
```

## Step 1: Build the AMI

```bash
cd packer
packer init .
packer validate -var-file=values.pkrvars.hcl .
packer build -var-file=values.pkrvars.hcl .
```

What Packer does:

1. Creates a temporary key pair and security group
2. Launches a temporary EC2 instance from the latest Amazon Linux 2023 AMI
3. Copies `setup.sh` to it and runs it with `sudo`
4. Stops the instance and creates the AMI
5. Deletes the temporary resources

## Step 2: Deploy with Terraform

```bash
terraform init
terraform validate
terraform plan 
terraform apply 
```

Keep `project_name`, `project_env` and `aws_region` the same as in Packer, or the AMI lookup finds nothing.

## Step 3: Verify

```bash
curl http://webapp.example.com/health.html   # use your domain
curl http://webapp.example.com/
```

The first returns `healthy`. The second shows the instance hostname and the app version. Allow a minute for boot and DNS.

## Releasing a new version

1. Change the version text in `packer/setup.sh`
2. Run `packer build` again
3. Run `terraform plan`: it shows the instance being replaced because a newer AMI exists
4. Run `terraform apply`

To roll back, revert the change and build again.

## Design decisions

**Why bake an AMI instead of using `user_data`?** Instances boot ready to serve, and package installation fails at build time rather than during a deployment. The trade-off is that every change needs a new image.

**Why both tools?** Packer produces the image. Terraform manages the lifecycle and state of the infrastructure that runs it.

**Why `locals` for the timestamp?** Variable defaults cannot call functions; locals can.

## Clean up

```bash
cd terraform && terraform destroy
```

Terraform does not remove the AMIs Packer created. Deregister them in the EC2 console and delete their snapshots to stop storage charges.
