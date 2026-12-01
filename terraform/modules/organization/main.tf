data "aws_organizations_organization" "current" {}

resource "aws_organizations_organizational_unit" "security" {
  name      = "Security"
  parent_id = data.aws_organizations_organization.current.roots[0].id
}

resource "aws_organizations_organizational_unit" "shared_services" {
  name      = "Shared-Services"
  parent_id = data.aws_organizations_organization.current.roots[0].id
}

resource "aws_organizations_organizational_unit" "workloads" {
  name      = "Workloads"
  parent_id = data.aws_organizations_organization.current.roots[0].id
}

resource "aws_organizations_organizational_unit" "sandbox" {
  name      = "Sandbox"
  parent_id = data.aws_organizations_organization.current.roots[0].id
}

locals {
  ou_ids = {
    security        = aws_organizations_organizational_unit.security.id
    shared_services = aws_organizations_organizational_unit.shared_services.id
    workloads       = aws_organizations_organizational_unit.workloads.id
    sandbox         = aws_organizations_organizational_unit.sandbox.id
  }
}

# Member accounts. Only the accounts listed in var.member_accounts are created.
# On destroy the account is CLOSED (close_on_deletion), which starts AWS's 90-day
# closure period. While closed accounts are still in that period the organization
# itself cannot be deleted.
resource "aws_organizations_account" "member" {
  for_each = var.member_accounts

  name              = each.value.name
  email             = each.value.email
  parent_id         = local.ou_ids[each.value.ou]
  role_name         = "OrganizationAccountAccessRole"
  close_on_deletion = true

  lifecycle {
    # role_name is only used at creation and is not returned by the API.
    ignore_changes = [role_name]
  }
}
