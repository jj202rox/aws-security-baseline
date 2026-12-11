# Pull-based delivery to a home lab with no inbound exposure: alerts are copied
# from SNS into an SQS queue, and a home-lab poller (n8n) reads and deletes them.
# SQS is always free up to 1M requests/month; polling once a minute uses ~90K.

resource "aws_sqs_queue" "alerts" {
  name                       = "${var.name_prefix}-alerts-homelab"
  sqs_managed_sse_enabled    = true
  message_retention_seconds  = 345600 # 4 days: covers a long home-lab outage
  visibility_timeout_seconds = 120
  receive_wait_time_seconds  = 0
}

data "aws_iam_policy_document" "queue" {
  statement {
    sid       = "AllowAlertsTopic"
    actions   = ["sqs:SendMessage"]
    resources = [aws_sqs_queue.alerts.arn]

    principals {
      type        = "Service"
      identifiers = ["sns.amazonaws.com"]
    }

    condition {
      test     = "ArnEquals"
      variable = "aws:SourceArn"
      values   = [var.topic_arn]
    }
  }

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["sqs:*"]
    resources = [aws_sqs_queue.alerts.arn]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_sqs_queue_policy" "alerts" {
  queue_url = aws_sqs_queue.alerts.id
  policy    = data.aws_iam_policy_document.queue.json
}

resource "aws_sns_topic_subscription" "queue" {
  topic_arn            = var.topic_arn
  protocol             = "sqs"
  endpoint             = aws_sqs_queue.alerts.arn
  raw_message_delivery = true
}

# Machine identity for the home-lab poller. It can only read and delete
# messages on this one queue. The access key is created outside Terraform
# (so the secret never lands in state) and goes straight into n8n.
resource "aws_iam_user" "poller" {
  #checkov:skip=CKV_AWS_273:A home-lab machine outside AWS has no role to assume; access is limited to one queue (and optionally one source IP).
  name = "${var.name_prefix}-homelab-poller"
  path = "/service/"
}

data "aws_iam_policy_document" "poller" {
  statement {
    sid       = "ReadAlertQueue"
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"]
    resources = [aws_sqs_queue.alerts.arn]

    dynamic "condition" {
      for_each = length(var.allowed_source_cidrs) > 0 ? [1] : []
      content {
        test     = "IpAddress"
        variable = "aws:SourceIp"
        values   = var.allowed_source_cidrs
      }
    }
  }
}

resource "aws_iam_user_policy" "poller" {
  #checkov:skip=CKV_AWS_40:A single inline policy on a single-purpose service user; no groups exist in this account.
  name   = "read-alert-queue"
  user   = aws_iam_user.poller.name
  policy = data.aws_iam_policy_document.poller.json
}
