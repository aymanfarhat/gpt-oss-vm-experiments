output "instance_name" {
  description = "Name of the Compute Engine instance."
  value       = google_compute_instance.codex.name
}

output "public_ip" {
  description = "Ephemeral public IP address assigned to the VM."
  value       = google_compute_instance.codex.network_interface[0].access_config[0].nat_ip
}

output "url" {
  description = "HTTP URL for the VM status page."
  value       = "http://${google_compute_instance.codex.network_interface[0].access_config[0].nat_ip}"
}

output "ssh_command" {
  description = "gcloud command for SSH access."
  value       = "gcloud compute ssh --zone ${local.selected_zone} ${google_compute_instance.codex.name} --project ${var.project_id}"
}
