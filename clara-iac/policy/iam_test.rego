package main_test

import data.main

import rego.v1

bucket := "arn:aws:s3:::clara-payments-service-mx"

objects := $"{bucket}/*"

service_account := "system:serviceaccount:payments-service:payments-service"

resource(type, after) := {
	"address": $"{type}.test",
	"type": type,
	"change": {"after": after, "after_unknown": {}},
}

plan(resources) := {"resource_changes": resources}

# A plan with one policy that has one statement.
statement(body) := plan([resource("aws_iam_policy", {"policy": json.marshal({"Statement": [body]})})])

allow(actions, resources) := statement({"Effect": "Allow", "Action": actions, "Resource": resources})

role(test, subject) := plan([resource("aws_iam_role", {"assume_role_policy": json.marshal({"Statement": [{
	"Effect": "Allow",
	"Action": "sts:AssumeRoleWithWebIdentity",
	"Condition": {test: {"oidc:sub": subject, "oidc:aud": "sts.amazonaws.com"}},
}]})})])

# Before the cluster exists, the trust policy is only visible as a data source.
trust_document(subject) := plan([resource("aws_iam_policy_document", {"statement": [{
	"actions": ["sts:AssumeRoleWithWebIdentity"],
	"condition": [{"test": "StringEquals", "values": [subject]}],
}]})])

test_least_privilege_passes if {
	count(main.deny) == 0 with input as allow(["s3:GetObject", "s3:PutObject"], objects)
	count(main.deny) == 0 with input as allow("s3:ListBucket", bucket)
	count(main.deny) == 0 with input as role("StringEquals", service_account)
	count(main.deny) == 0 with input as trust_document(service_account)
}

test_actions_outside_the_list_are_denied if {
	every action in ["s3:*", "s3:Get*", "s3:DeleteBucket", "s3:GetObjct", "*"] {
		msg := $"aws_iam_policy.test: action \"{action}\" is not in allowed_actions"
		main.deny == {msg} with input as allow(action, objects)
	}
}

test_wildcard_resources_are_denied if {
	every arn in ["*", "arn:aws:s3:::*/*", "arn:aws:s3:::clara-*", "arn:aws:s3:::clara-?/*"] {
		msg := $"aws_iam_policy.test: resource \"{arn}\" is a wildcard"
		main.deny == {msg} with input as allow("s3:GetObject", arn)
	}
}

test_not_action_and_not_resource_are_denied if {
	not_action := {"Effect": "Allow", "NotAction": "iam:*", "Resource": objects}
	not_action_msg := "aws_iam_policy.test: NotAction grants everything except what it lists"
	main.deny == {not_action_msg} with input as statement(not_action)

	not_resource := {"Effect": "Allow", "Action": "s3:GetObject", "NotResource": bucket}
	not_resource_msg := "aws_iam_policy.test: NotResource grants everything except what it lists"
	main.deny == {not_resource_msg} with input as statement(not_resource)
}

test_unreadable_policy_is_denied if {
	unknown := {
		"address": "aws_iam_policy.test",
		"type": "aws_iam_policy",
		"change": {"after": {}, "after_unknown": {"policy": true}},
	}
	msg := "aws_iam_policy.test: policy is not known at plan time, so it cannot be checked"
	main.deny == {msg} with input as plan([unknown])
}

test_aws_managed_policy_is_denied if {
	arn := "arn:aws:iam::aws:policy/AdministratorAccess"
	msg := $"aws_iam_role_policy_attachment.test: attaches the AWS managed policy {arn}"
	main.deny == {msg} with input as plan([resource("aws_iam_role_policy_attachment", {"policy_arn": arn})])
}

test_policies_inside_the_role_are_denied if {
	every field in ["inline_policy", "managed_policy_arns"] {
		msg := $"aws_iam_role.test: use aws_iam_policy instead of {field}, so it can be checked"
		main.deny == {msg} with input as plan([resource("aws_iam_role", {field: ["any"]})])
	}
}

test_wildcard_trust_is_denied if {
	every subject in ["system:serviceaccount:*:*", "system:serviceaccount:payments-service:*"] {
		role_msg := $"aws_iam_role.test: trust policy accepts the wildcard \"{subject}\""
		main.deny == {role_msg} with input as role("StringEquals", subject)

		document_msg := $"aws_iam_policy_document.test: trust policy accepts the wildcard \"{subject}\""
		main.deny == {document_msg} with input as trust_document(subject)
	}
}

test_trust_without_string_equals_is_denied if {
	msg := "aws_iam_role.test: trust policy uses StringLike, expected StringEquals"
	main.deny == {msg} with input as role("StringLike", service_account)
}

test_trust_without_a_service_account_is_denied if {
	msg := "aws_iam_role.test: trust policy does not name a service account"
	main.deny == {msg} with input as role("StringEquals", "sts.amazonaws.com")

	trust := json.marshal({"Statement": [{"Effect": "Allow", "Action": "sts:AssumeRoleWithWebIdentity"}]})
	main.deny == {msg} with input as plan([resource("aws_iam_role", {"assume_role_policy": trust})])
}

test_two_service_accounts_are_denied if {
	msg := "aws_iam_role.test: trust policy names more than one service account"
	main.deny == {msg} with input as role("StringEquals", [service_account, "system:serviceaccount:other:other"])
}

test_registry_modules_are_skipped if {
	third_party := object.union(
		resource("aws_iam_role_policy_attachment", {"policy_arn": "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"}),
		{"address": "module.eks.aws_iam_role_policy_attachment.this"},
	)
	count(main.deny) == 0 with input as plan([third_party])
}
