resource "google_project_service" "compute" {
  service = "compute.googleapis.com"
  # Disabling Compute on destroy would delete every VM of the project; keep it on.
  disable_on_destroy = false
}

resource "google_compute_network" "main" {
  name                    = "${var.name}-vpc"
  auto_create_subnetworks = false

  depends_on = [google_project_service.compute]
}

# Subnet for the GKE cluster: nodes take IPs from the primary range,
# pods and services from the two secondary ranges.
resource "google_compute_subnetwork" "gke" {
  name                     = "${var.name}-gke-subnet"
  network                  = google_compute_network.main.id
  region                   = var.region
  ip_cidr_range            = var.subnet_cidr
  private_ip_google_access = true # private nodes reach Google APIs without a public IP

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = var.pods_cidr
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = var.services_cidr
  }
}

# Cloud NAT gives private nodes outbound internet access (GitHub, image registries).
resource "google_compute_router" "main" {
  name    = "${var.name}-router"
  network = google_compute_network.main.id
  region  = var.region
}

resource "google_compute_router_nat" "main" {
  name                               = "${var.name}-nat"
  router                             = google_compute_router.main.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}
