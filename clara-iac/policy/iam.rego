# Least-privilege checks for the IAM in a Terraform plan (terraform show -json).
package main

import rego.v1

# Adding a permission means adding it here too, so it shows up in review.
allowed_actions := {
	"s3:ListBucket",
	"s3:GetObject",
	"s3:PutObject",
}

# Registry modules manage their own IAM. Everything else in the plan is checked.
third_party := ["module.eks.", "module.vpc."]

policy_types := {"aws_iam_policy", "aws_iam_role_policy", "aws_iam_user_policy", "aws_iam_group_policy"}

attachment_types := {
	"aws_iam_policy_attachment",
	"aws_iam_role_policy_attachment",
	"aws_iam_user_policy_attachment",
	"aws_iam_group_policy_attachment",
}

planned contains rc if {
	some rc in input.resource_changes
	rc.change.after != null
	not is_third_party(rc.address)
}

is_third_party(address) if {
	some prefix in third_party
	startswith(address, prefix)
}

as_array(x) := x if is_array(x)

as_array(x) := [x] if not is_array(x)

# --- permissions ---

statements contains {"address": rc.address, "body": statement} if {
	some rc in planned
	rc.type in policy_types
	some statement in as_array(json.unmarshal(rc.change.after.policy).Statement)
	statement.Effect == "Allow"
}

deny contains msg if {
	some s in statements
	some action in as_array(s.body.Action)
	not action in allowed_actions
	msg := sprintf("%s: action %q is not in allowed_actions", [s.address, action])
}

# The only wildcard accepted is a final "/*", the objects inside a named bucket.
deny contains msg if {
	some s in statements
	some resource in as_array(s.body.Resource)
	regex.match(`[*?]`, trim_suffix(resource, "/*"))
	msg := sprintf("%s: resource %q is a wildcard", [s.address, resource])
}

deny contains msg if {
	some s in statements
	some key in ["NotAction", "NotResource"]
	s.body[key]
	msg := sprintf("%s: %s grants everything except what it lists", [s.address, key])
}

# A policy the check cannot read must not pass.
deny contains msg if {
	some rc in planned
	rc.type in policy_types
	rc.change.after_unknown.policy == true
	msg := sprintf("%s: policy is not known at plan time, so it cannot be checked", [rc.address])
}

deny contains msg if {
	some rc in planned
	rc.type in attachment_types
	regex.match(`^arn:[^:]+:iam::aws:policy/`, rc.change.after.policy_arn)
	msg := sprintf("%s: attaches the AWS managed policy %s", [rc.address, rc.change.after.policy_arn])
}

deny contains msg if {
	some rc in planned
	rc.type == "aws_iam_role"
	some field in ["inline_policy", "managed_policy_arns"]
	count(rc.change.after[field]) > 0
	msg := sprintf("%s: use aws_iam_policy instead of %s, so it can be checked", [rc.address, field])
}

# --- trust ---

# Before the cluster exists, the trust policy is a data source read during apply.
trust_conditions contains {"address": rc.address, "test": c.test, "values": c.values} if {
	some rc in planned
	rc.type == "aws_iam_policy_document"
	some statement in rc.change.after.statement
	"sts:AssumeRoleWithWebIdentity" in statement.actions
	some c in statement.condition
}

# Afterwards, it is JSON on the role.
trust_conditions contains {"address": rc.address, "test": test, "values": as_array(value)} if {
	some rc in planned
	rc.type == "aws_iam_role"
	some statement in as_array(json.unmarshal(rc.change.after.assume_role_policy).Statement)
	some test, variables in statement.Condition
	some value in variables
}

deny contains msg if {
	some c in trust_conditions
	c.test != "StringEquals"
	msg := sprintf("%s: trust policy uses %s, expected StringEquals", [c.address, c.test])
}

deny contains msg if {
	some c in trust_conditions
	some value in c.values
	contains(value, "*")
	msg := sprintf("%s: trust policy accepts the wildcard %q", [c.address, value])
}

trusts_one_service_account(address) if {
	some c in trust_conditions
	c.address == address
	some value in c.values
	startswith(value, "system:serviceaccount:")
}

deny contains msg if {
	some address in trust_sources
	not trusts_one_service_account(address)
	msg := sprintf("%s: trust policy does not name a service account", [address])
}

trust_sources contains rc.address if {
	some rc in planned
	rc.type == "aws_iam_policy_document"
	some statement in rc.change.after.statement
	"sts:AssumeRoleWithWebIdentity" in statement.actions
}

trust_sources contains rc.address if {
	some rc in planned
	rc.type == "aws_iam_role"
	rc.change.after.assume_role_policy
}

deny contains msg if {
	some address in trust_sources
	service_accounts := {value |
		some c in trust_conditions
		c.address == address
		some value in c.values
		startswith(value, "system:serviceaccount:")
	}
	count(service_accounts) > 1
	msg := sprintf("%s: trust policy names more than one service account", [address])
}
