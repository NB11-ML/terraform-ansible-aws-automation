# Automated AWS Provisioning & Configuration Pipeline (Terraform + Ansible)

An end-to-end Infrastructure as Code (IaC) and Configuration Management workflow that provisions multi-tier AWS EC2 infrastructure deterministically with **Terraform** (`for_each`) and configures targeted server roles dynamically with **Ansible** (`amazon.aws.aws_ec2` inventory plugin)—eliminating hardcoded IP addresses and manual inventory files.

---

## Architecture & Workflow

```text
[ Local Workstation ]
   │
   ├── 1. ./create_key.sh ──────────► Generates local Ed25519 SSH key pair (keys/lab_key*)
   │
   ├── 2. terraform apply ──────────► Provisions AWS Key Pair, Security Group & EC2s via for_each
   │                                    ├── prod-web (Tags: Environment=prod, Role=web)
   │                                    └── prod-db  (Tags: Environment=prod, Role=db)
   │
   └── 3. ansible-playbook site.yml ► Queries AWS EC2 API via amazon.aws.aws_ec2 plugin
                                        ├── Auto-groups hosts by ec2_tags.Role (@role_web, @role_db)
                                        ├── Targets @role_web only (@role_db remains untouched)
                                        └── Runs idempotent webserver role (Nginx + Jinja2 + Handler)
```

---

## Repository Structure

```text
terraform-ansible-aws-automation/
├── create_key.sh                     # Generates local Ed25519 SSH key pair into ignored keys/ dir
├── .gitignore                        # Excludes private keys, .terraform/ binaries, and *.tfstate
├── terraform/
│   ├── main.tf                       # AWS provider, data sources, SG rules, key pair, for_each EC2s
│   ├── outputs.tf                    # Structured map output of instance IDs, public IPs, and tags
│   └── .terraform.lock.hcl           # Pinned AWS provider dependency lockfile
└── ansible/
    ├── ansible.cfg                   # Default inventory path, SSH key, user, and silent Python discovery
    ├── site.yml                      # Top-level playbook targeting dynamic group role_web
    ├── inventory/
    │   └── aws_ec2.yml               # AWS dynamic inventory plugin filtering & tag-based grouping
    └── roles/
        └── webserver/
            ├── defaults/main.yml     # Overridable default variables (lowest precedence)
            ├── tasks/main.yml        # Idempotent Nginx package, template, and service tasks
            ├── templates/
            │   └── index.html.j2     # Jinja2 landing page rendering EC2 facts & AWS tags
            └── handlers/main.yml     # Event-driven Nginx restart triggered only on config changes
```

---

## Prerequisites

* **Terraform** `>= 1.5`
* **Ansible** `>= 2.15` with the `amazon.aws` collection (`ansible-galaxy collection install amazon.aws`)
* **Python 3** with `boto3` and `botocore` installed in Ansible's Python environment
* **AWS CLI** configured with credentials authorized to manage EC2, VPC Security Groups, and Key Pairs

---

## Quick Start & Execution

### 1. Generate Local SSH Keys
```bash
chmod +x create_key.sh
./create_key.sh
```

### 2. Provision Infrastructure with Terraform
```bash
cd terraform
terraform init
terraform apply -var="my_ip_cidr=$(curl -s [https://checkip.amazonaws.com](https://checkip.amazonaws.com))/32"
```

### 3. Verify Dynamic Inventory & Run Ansible Playbook
```bash
cd ../ansible

# Confirm AWS API discovery and dynamic tag groups (@role_web, @role_db)
ansible-inventory --graph

# Verify SSH connectivity across discovered instances
ansible all -m ping

# Configure web tier and verify idempotency (second run reports changed=0)
ansible-playbook site.yml
ansible-playbook site.yml
```

### 4. Validate Live Web Tier & Tear Down Resources
```bash
# Query the prod-web public IP returned by Terraform outputs
curl -s http://<PROD_WEB_PUBLIC_IP>

# Destroy all AWS resources to prevent ongoing charges
cd ../terraform
terraform destroy -var="my_ip_cidr=$(curl -s [https://checkip.amazonaws.com](https://checkip.amazonaws.com))/32"
```

---

## Key Engineering Practices Demonstrated

* **Deterministic Multi-Instance Scaling (`for_each`):** Uses a `map(object)` variable (`web` and `db`) rather than numeric `count` indexes so removing or modifying one tier never forces replacement of unrelated instances.
* **Zero-Hardcoded-IP Handoff:** Ansible discovers running `Environment=prod` EC2 instances directly from the AWS API and maps `ec2_tags.Role` into `@role_web` and `@role_db` inventory groups.
* **Idempotent Role Design:** Combines `apt` cache TTLs (`cache_valid_time: 3600`), Jinja2 templating, and `notify` handlers so repeat playbook runs execute with `changed=0` and zero unnecessary service restarts.
* **Credential & State Hygiene:** Keeps private SSH keys in a gitignored directory, uploads only the `.pub` key to AWS, and excludes Terraform state files and provider binaries from version control.