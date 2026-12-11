locals {
  api_call = ["AWS API Call via CloudTrail"]

  # Rules that match CloudTrail API calls. Each sends a one-line summary to SNS.
  api_rules = {
    cloudtrail-tampering = {
      description = "Someone stopped, deleted or changed the audit trail"
      pattern = {
        source        = ["aws.cloudtrail"]
        "detail-type" = local.api_call
        detail = {
          eventSource = ["cloudtrail.amazonaws.com"]
          eventName   = ["StopLogging", "DeleteTrail", "UpdateTrail", "PutEventSelectors"]
        }
      }
    }

    s3-public-access-change = {
      description = "A bucket policy, ACL or public access block was changed or removed"
      pattern = {
        source        = ["aws.s3"]
        "detail-type" = local.api_call
        detail = {
          eventSource = ["s3.amazonaws.com"]
          eventName = [
            "PutBucketPolicy", "DeleteBucketPolicy", "PutBucketAcl",
            "PutBucketPublicAccessBlock", "DeleteBucketPublicAccessBlock",
            "PutAccountPublicAccessBlock", "DeleteAccountPublicAccessBlock",
          ]
        }
      }
    }

    security-group-open-to-internet = {
      description = "A security group rule now allows inbound traffic from anywhere"
      pattern = {
        source        = ["aws.ec2"]
        "detail-type" = local.api_call
        detail = {
          eventSource = ["ec2.amazonaws.com"]
          eventName   = ["AuthorizeSecurityGroupIngress"]
          "$or" = [
            { requestParameters = { ipPermissions = { items = { ipRanges = { items = { cidrIp = ["0.0.0.0/0"] } } } } } },
            { requestParameters = { ipPermissions = { items = { ipv6Ranges = { items = { cidrIpv6 = ["::/0"] } } } } } },
          ]
        }
      }
    }

    guardrail-disabled = {
      description = "Default EBS encryption was turned off or the Access Analyzer was deleted"
      pattern = {
        source        = ["aws.ec2", "aws.access-analyzer"]
        "detail-type" = local.api_call
        detail = {
          eventName = ["DisableEbsEncryptionByDefault", "DeleteAnalyzer"]
        }
      }
    }

    root-user-activity = {
      description = "The root user signed in or made an API call"
      pattern = {
        "detail-type" = ["AWS API Call via CloudTrail", "AWS Console Sign In via CloudTrail"]
        detail = {
          userIdentity = { type = ["Root"] }
        }
      }
    }
  }

  all_rule_names = concat(
    [for k, _ in local.api_rules : "${var.name_prefix}-${k}"],
    var.enable_access_analyzer_alerts ? ["${var.name_prefix}-access-analyzer-finding"] : [],
  )
}

resource "aws_sns_topic" "alerts" {
  #checkov:skip=CKV_AWS_26:EventBridge cannot publish to a topic encrypted with the AWS-managed SNS key; a customer KMS key costs $1/month. Alerts contain no secrets.
  name = "${var.name_prefix}-security-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email # AWS emails a confirmation link; alerts start after it is clicked
}

data "aws_iam_policy_document" "alerts" {
  statement {
    sid = "AccountOwnerManage"
    actions = [
      "sns:GetTopicAttributes", "sns:SetTopicAttributes", "sns:AddPermission", "sns:RemovePermission",
      "sns:DeleteTopic", "sns:Subscribe", "sns:ListSubscriptionsByTopic", "sns:Publish",
    ]
    resources = [aws_sns_topic.alerts.arn]

    principals {
      type        = "AWS"
      identifiers = ["arn:${var.partition}:iam::${var.account_id}:root"]
    }
  }

  statement {
    sid       = "AllowOnlyOurEventBridgeRules"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]

    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com"]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${var.partition}:events:${var.region}:${var.account_id}:rule/${var.name_prefix}-*"]
    }
  }
}

resource "aws_sns_topic_policy" "alerts" {
  arn    = aws_sns_topic.alerts.arn
  policy = data.aws_iam_policy_document.alerts.json
}

resource "aws_cloudwatch_event_rule" "api" {
  for_each = local.api_rules

  name          = "${var.name_prefix}-${each.key}"
  description   = each.value.description
  event_pattern = jsonencode(each.value.pattern)
}

resource "aws_cloudwatch_event_target" "api" {
  for_each = local.api_rules

  rule = aws_cloudwatch_event_rule.api[each.key].name
  arn  = aws_sns_topic.alerts.arn

  input_transformer {
    input_paths = {
      event  = "$.detail.eventName"
      source = "$.detail.eventSource"
      who    = "$.detail.userIdentity.arn"
      ip     = "$.detail.sourceIPAddress"
      time   = "$.time"
      region = "$.region"
    }
    input_template = "\"[${var.name_prefix}] ${each.value.description}: <event> (<source>) by <who> from <ip> in <region> at <time>\""
  }
}

resource "aws_cloudwatch_event_rule" "access_analyzer" {
  count = var.enable_access_analyzer_alerts ? 1 : 0

  name        = "${var.name_prefix}-access-analyzer-finding"
  description = "IAM Access Analyzer found a resource shared outside the account"
  event_pattern = jsonencode({
    source        = ["aws.access-analyzer"]
    "detail-type" = ["Access Analyzer Finding"]
    detail        = { status = ["ACTIVE"] }
  })
}

resource "aws_cloudwatch_event_target" "access_analyzer" {
  count = var.enable_access_analyzer_alerts ? 1 : 0

  rule = aws_cloudwatch_event_rule.access_analyzer[0].name
  arn  = aws_sns_topic.alerts.arn

  input_transformer {
    input_paths = {
      type     = "$.detail.resourceType"
      resource = "$.detail.resource"
      id       = "$.detail.id"
    }
    input_template = "\"[${var.name_prefix}] Access Analyzer: <type> <resource> is accessible from outside the account (finding <id>)\""
  }
}
