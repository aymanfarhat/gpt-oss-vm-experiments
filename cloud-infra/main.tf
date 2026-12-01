locals {
  selected_zone = var.zone == null || trimspace(var.zone) == "" ? "europe-west4-b" : var.zone
  system_env_exports = join("\n", [
    for key in sort(keys(var.system_env_vars)) :
    format("export %s='%s'", key, replace(var.system_env_vars[key], "'", "'\\''"))
  ])
  vllm_compose_yaml = file("${path.module}/docker/vllm/compose.yaml")
  vllm_env_file = join("\n", [
    "COMPOSE_PROJECT_NAME=vllm",
    "HF_TOKEN=${var.huggingface_token}",
    "VLLM_GPU_MEMORY_UTILIZATION=${var.vllm_gpu_memory_utilization}",
    "VLLM_IMAGE=${var.vllm_image}",
    "VLLM_MAX_MODEL_LEN=${var.vllm_max_model_len}",
    "VLLM_MAX_NUM_BATCHED_TOKENS=${var.vllm_max_num_batched_tokens}",
    "VLLM_MODEL=${var.vllm_model}",
    "VLLM_PORT=${var.vllm_port}",
    "VLLM_TENSOR_PARALLEL_SIZE=${var.vllm_tensor_parallel_size}",
  ])
  startup_script = replace(
    replace(
      replace(file("${path.module}/scripts/startup.sh"), "__SYSTEM_ENVIRONMENT_EXPORTS__", local.system_env_exports),
      "__VLLM_ENV_FILE__",
      local.vllm_env_file
    ),
    "__VLLM_COMPOSE_YAML__",
    local.vllm_compose_yaml
  )
}

data "google_compute_image" "boot" {
  family  = var.boot_image_family
  project = var.boot_image_project
}

resource "google_compute_network" "codex" {
  name                    = "${var.instance_name}-network"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "codex" {
  name          = "${var.instance_name}-subnet"
  ip_cidr_range = "10.10.0.0/24"
  network       = google_compute_network.codex.id
  region        = var.region
}

resource "google_compute_firewall" "allow_ssh" {
  name    = "${var.instance_name}-allow-ssh"
  network = google_compute_network.codex.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = var.ssh_source_ranges
  target_tags   = [var.instance_name]
}

resource "terraform_data" "bootstrap" {
  input = sha256(local.startup_script)
}

resource "google_compute_instance" "codex" {
  name         = var.instance_name
  machine_type = var.machine_type
  zone         = local.selected_zone
  tags         = [var.instance_name]

  can_ip_forward      = false
  deletion_protection = false
  enable_display      = false

  boot_disk {
    auto_delete = true
    device_name = var.instance_name

    initialize_params {
      image = data.google_compute_image.boot.self_link
      size  = var.boot_disk_size_gb
      type  = "pd-balanced"
    }

    mode = "READ_WRITE"
  }

  guest_accelerator {
    count = var.gpu_count
    type  = "projects/${var.project_id}/zones/${local.selected_zone}/acceleratorTypes/${var.gpu_type}"
  }

  labels = {
    app = var.instance_name
  }

  network_interface {
    subnetwork = google_compute_subnetwork.codex.id
    stack_type = "IPV4_ONLY"

    access_config {
      network_tier = "PREMIUM"
    }
  }

  reservation_affinity {
    type = "NO_RESERVATION"
  }

  scheduling {
    automatic_restart   = true
    on_host_maintenance = "TERMINATE"
    preemptible         = false
    provisioning_model  = "STANDARD"
  }

  service_account {
    scopes = var.service_account_scopes
  }

  shielded_instance_config {
    enable_integrity_monitoring = true
    enable_secure_boot          = false
    enable_vtpm                 = true
  }

  metadata_startup_script = local.startup_script

  lifecycle {
    replace_triggered_by = [
      terraform_data.bootstrap,
    ]
  }
}
