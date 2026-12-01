# GCP Codex GPU VM

Terraform setup for a GCP GPU VM named `codex-gpt-oss-120` with:

- A custom VPC and subnet.
- A single `a2-ultragpu-1g` Compute Engine VM with one NVIDIA A100 80 GB GPU.
- An SSH firewall rule for port 22.
- GPU-safe scheduling with host maintenance set to `TERMINATE`.
- The active Base-cu129 Deep Learning VM image family: Ubuntu 24.04, Python 3.12, CUDA 12.9, NVIDIA driver 580.
- A startup script that installs tmux, git, bubblewrap, gawk, nvitop, Docker, NVIDIA Container Toolkit, vLLM, NVM, Node.js 24, and the Codex CLI.
- vLLM serving `openai/gpt-oss-120b` through an OpenAI-compatible API bound to `127.0.0.1:8000`.
- A 500 GB boot disk for data and model storage.

The example region is `us-central1` and the example zone is `us-central1-a`. A single Compute Engine VM must be created in one concrete zone; GCP will not automatically try another zone if the selected zone is stocked out.
GCP uses region names like `europe-west1` or `us-central1`, not AWS-style names like `eu-west1`.

## Usage

```sh
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars for your local project/zone/source ranges.

terraform init
terraform fmt
terraform validate
terraform apply
```

After apply finishes, Terraform prints `ssh_command`, `vllm_base_url`, and `vllm_ssh_tunnel_command` outputs.

The VM boot provisioning script lives at `scripts/startup.sh`. It runs whenever a new VM boots for the first time.
Codex is installed with the standalone installer into `/usr/local/bin` so it is visible to all users.
nvitop is installed into `/opt/nvitop` and symlinked into `/usr/local/bin` so it is visible to all users.
The boot image family is `deeplearning-platform-release/common-cu129-ubuntu-2404-nvidia-580`, the Base-cu129 Ubuntu 24.04 CUDA 12.9 Deep Learning VM image family.
Set non-secret shell environment variables with `system_env_vars` in `terraform.tfvars`. They are written to `/etc/profile.d/codex-env.sh`, sourced from `/etc/bash.bashrc`, and loaded during startup provisioning.
Set `huggingface_token` in `terraform.tfvars` if the model requires authenticated Hugging Face access. This raw tfvars path is convenient but not secure because values can land in Terraform state and VM startup metadata.

vLLM is not exposed externally. From the VM, use `http://127.0.0.1:8000/v1`. From your workstation, run the `vllm_ssh_tunnel_command` output and call the same local port.

SSH is allowed by `ssh_source_ranges`. The MVP default is `["0.0.0.0/0"]`; for a safer setup, set it to your public IP as `["x.x.x.x/32"]` in `terraform.tfvars`.

## Cleanup

```sh
terraform destroy
```
