variable "project_id" {
  description = "GCP project ID where the VM will be created."
  type        = string
}

variable "region" {
  description = "GCP region for the network resources. For EU placement, use a GCP Europe region such as europe-west1."
  type        = string
}

variable "zone" {
  description = "GCP zone for the VM. A single VM must use one concrete zone; use europe-west4-b by default because europe-west4-a can stock out for A100."
  type        = string
}

variable "machine_type" {
  description = "Compute Engine machine type for the GPU VM."
  type        = string
}

variable "ssh_source_ranges" {
  description = "CIDR ranges allowed to SSH to the VM. For a safer setup, replace 0.0.0.0/0 with your public IP as x.x.x.x/32."
  type        = list(string)
}

variable "instance_name" {
  description = "Name of the Compute Engine instance and related network resources."
  type        = string
}

variable "boot_image_project" {
  description = "GCP project containing the Deep Learning VM CUDA/GPU image."
  type        = string
}

variable "boot_image_family" {
  description = "Deep Learning VM image family with CUDA/NVIDIA tooling preinstalled."
  type        = string
}

variable "boot_disk_size_gb" {
  description = "Boot disk size in GB for model/data workspace."
  type        = number
}

variable "gpu_type" {
  description = "GCP accelerator type for the attached GPU."
  type        = string
}

variable "gpu_count" {
  description = "Number of GPUs to attach to the VM."
  type        = number
}

variable "service_account_scopes" {
  description = "OAuth scopes for the VM default service account."
  type        = list(string)
}

variable "system_env_vars" {
  description = "Non-secret environment variables to write to /etc/profile.d/codex-env.sh and load from /etc/bash.bashrc for all users."
  type        = map(string)
  default     = {}

  validation {
    condition = alltrue([
      for key in keys(var.system_env_vars) : can(regex("^[A-Za-z_][A-Za-z0-9_]*$", key))
    ])
    error_message = "system_env_vars keys must be valid shell variable names such as OLLAMA_HOST or HF_HOME."
  }
}

variable "huggingface_token" {
  description = "Hugging Face token used by vLLM to download gated/private models. Prefer Secret Manager for production use."
  type        = string
  default     = ""
  sensitive   = true
}

variable "vllm_model" {
  description = "Hugging Face model ID served by vLLM."
  type        = string
  default     = "openai/gpt-oss-120b"
}

variable "vllm_image" {
  description = "Docker image used for vLLM's OpenAI-compatible server."
  type        = string
  default     = "vllm/vllm-openai:latest"
}

variable "vllm_port" {
  description = "Host-local port where the vLLM OpenAI-compatible API is exposed."
  type        = number
  default     = 8000
}

variable "vllm_tensor_parallel_size" {
  description = "Tensor parallel size passed to vLLM."
  type        = number
  default     = 1
}

variable "vllm_gpu_memory_utilization" {
  description = "Fraction of GPU memory vLLM may use for model weights and KV cache."
  type        = number
  default     = 0.95
}

variable "vllm_max_model_len" {
  description = "Maximum model context length passed to vLLM."
  type        = number
  default     = 32768
}

variable "vllm_max_num_batched_tokens" {
  description = "Maximum number of batched tokens passed to vLLM."
  type        = number
  default     = 4096
}
