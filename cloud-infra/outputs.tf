output "instance_name" {
  description = "Name of the Compute Engine instance."
  value       = google_compute_instance.codex.name
}

output "public_ip" {
  description = "Ephemeral public IP address assigned to the VM."
  value       = google_compute_instance.codex.network_interface[0].access_config[0].nat_ip
}

output "ssh_command" {
  description = "gcloud command for SSH access."
  value       = "gcloud compute ssh --zone ${local.selected_zone} ${google_compute_instance.codex.name} --project ${var.project_id}"
}

output "vllm_base_url" {
  description = "OpenAI-compatible vLLM API base URL from inside the VM."
  value       = "http://127.0.0.1:${var.vllm_port}/v1"
}

output "vllm_ssh_tunnel_command" {
  description = "gcloud command to expose the VM-local vLLM API on localhost from your workstation."
  value       = "gcloud compute ssh --zone ${local.selected_zone} ${google_compute_instance.codex.name} --project ${var.project_id} -- -L ${var.vllm_port}:127.0.0.1:${var.vllm_port}"
}
