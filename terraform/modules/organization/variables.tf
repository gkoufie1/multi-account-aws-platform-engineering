variable "project_name" {
  type = string
}

variable "member_accounts" {
  description = "Member accounts to create, keyed by a short name. ou must be one of: security, shared_services, workloads, sandbox."
  type = map(object({
    name  = string
    email = string
    ou    = string
  }))
  default = {}

  validation {
    condition     = alltrue([for a in values(var.member_accounts) : contains(["security", "shared_services", "workloads", "sandbox"], a.ou)])
    error_message = "Each account's ou must be one of: security, shared_services, workloads, sandbox."
  }
}
