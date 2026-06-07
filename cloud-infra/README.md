# GCP Codex GPU VM

Terraform setup for a GCP GPU VM named `codex-gpt-oss-120` with:

- A custom VPC and subnet.
- A single `a2-highgpu-1g` Compute Engine VM with one NVIDIA A100 40 GB GPU.
- HTTP and SSH firewall rules for ports 80 and 22.
- GPU-safe scheduling with host maintenance set to `TERMINATE`.
- The active Base-cu129 Deep Learning VM image family: Ubuntu 24.04, Python 3.12, CUDA 12.9, NVIDIA driver 580.
- A startup script that installs nginx, tmux, git, bubblewrap, gawk, nvitop, Ollama, NVM, Node.js 24, and the Codex CLI.
- A 300 GB boot disk for data and model storage.

The default region is `europe-west4` and the default zone is `europe-west4-b`. A single Compute Engine VM must be created in one concrete zone; GCP will not automatically try another zone if `europe-west4-a` is stocked out.
GCP uses region names like `europe-west1`, not AWS-style names like `eu-west1`.

## Usage

```sh
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars for your local project/zone/source ranges.

terraform init
terraform fmt
terraform validate
terraform apply
```

After apply finishes, Terraform prints a `url` output and an `ssh_command` output.

The VM boot provisioning script lives at `scripts/startup.sh`. It runs whenever a new VM boots for the first time.
Codex is installed with the standalone installer into `/usr/local/bin` so it is visible to all users.
nvitop is installed into `/opt/nvitop` and symlinked into `/usr/local/bin` so it is visible to all users.
The boot image family is `deeplearning-platform-release/common-cu129-ubuntu-2404-nvidia-580`, the Base-cu129 Ubuntu 24.04 CUDA 12.9 Deep Learning VM image family.
Set non-secret shell environment variables with `system_env_vars` in `terraform.tfvars`. They are written to `/etc/profile.d/codex-env.sh`, sourced from `/etc/bash.bashrc`, and loaded during startup provisioning.

SSH is allowed by `ssh_source_ranges`. The MVP default is `["0.0.0.0/0"]`; for a safer setup, set it to your public IP as `["x.x.x.x/32"]` in `terraform.tfvars`.

## Cleanup

```sh
terraform destroy
```
