resource "aws_s3_bucket" "storage" {
  count = local.s3_count

  bucket        = local.s3_bucket
  force_destroy = true
  tags          = local.tags

  lifecycle {
    precondition {
      condition     = local.s3_bucket != null
      error_message = "s3_bucket is required when s3_bucket_managed is true."
    }
  }
}

resource "aws_s3_bucket_public_access_block" "storage" {
  count = local.s3_count

  bucket                  = aws_s3_bucket.storage[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "storage" {
  count = local.s3_count

  bucket = aws_s3_bucket.storage[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "storage" {
  count = local.s3_count

  bucket = aws_s3_bucket.storage[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_ownership_controls" "storage" {
  count = local.s3_count

  bucket = aws_s3_bucket.storage[0].id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "storage" {
  count = local.s3_count

  bucket = aws_s3_bucket.storage[0].id
  acl    = "private"

  depends_on = [aws_s3_bucket_ownership_controls.storage]
}

data "aws_iam_policy_document" "storage" {
  count = local.s3_count

  statement {
    sid       = "DenyObjectVersionDeletion"
    effect    = "Deny"
    actions   = ["s3:DeleteObjectVersion"]
    resources = ["${aws_s3_bucket.storage[0].arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

resource "aws_s3_bucket_policy" "storage" {
  count = local.s3_count

  bucket = aws_s3_bucket.storage[0].id
  policy = data.aws_iam_policy_document.storage[0].json

  depends_on = [aws_s3_bucket_public_access_block.storage]
}

# https://docs.aws.amazon.com/AmazonS3/latest/userguide/lifecycle-expire-general-considerations.html
resource "aws_s3_bucket_lifecycle_configuration" "storage" {
  count = local.s3_count

  bucket = aws_s3_bucket.storage[0].id

  rule {
    id     = "${local.s3_rule_prefix}-versioning-${local.s3_rule_suffix}"
    status = "Enabled"

    filter {
      prefix = ""
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  rule {
    id     = "${local.s3_rule_prefix}-transition-${local.s3_rule_suffix}"
    status = "Enabled"

    filter {
      prefix = ""
    }

    transition {
      days          = 0
      storage_class = "INTELLIGENT_TIERING"
    }
  }

  dynamic "rule" {
    for_each = local.s3_expiration_days > 0 ? [local.s3_expiration_days] : []

    content {
      id     = "${local.s3_rule_prefix}-expiration-${local.s3_rule_suffix}"
      status = "Enabled"

      filter {
        prefix = ""
      }

      expiration {
        days = rule.value
      }
    }
  }
}

resource "aws_s3_bucket" "backup" {
  count = local.s3_replication_count

  bucket        = local.s3_backup_bucket
  force_destroy = true
  tags          = local.tags
}

resource "aws_s3_bucket_public_access_block" "backup" {
  count = local.s3_replication_count

  bucket                  = aws_s3_bucket.backup[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

data "aws_iam_policy_document" "backup" {
  count = local.s3_replication_count

  statement {
    sid       = "DenyObjectVersionDeletion"
    effect    = "Deny"
    actions   = ["s3:DeleteObjectVersion"]
    resources = ["${aws_s3_bucket.backup[0].arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

resource "aws_s3_bucket_policy" "backup" {
  count = local.s3_replication_count

  bucket = aws_s3_bucket.backup[0].id
  policy = data.aws_iam_policy_document.backup[0].json

  depends_on = [aws_s3_bucket_public_access_block.backup]
}

resource "aws_s3_bucket_versioning" "backup" {
  count = local.s3_replication_count

  bucket = aws_s3_bucket.backup[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "backup" {
  count = local.s3_replication_count

  bucket = aws_s3_bucket.backup[0].id

  rule {
    id     = "${local.s3_parts[0]}-backup-versioning-${local.s3_parts[1]}"
    status = "Enabled"

    filter {
      prefix = ""
    }

    noncurrent_version_expiration {
      noncurrent_days = 90 # minimum for GLACIER
    }
  }
}

resource "aws_iam_role" "replication" {
  count = local.s3_replication_count

  name = "${local.s3_replication_name}-role"
  path = "/"
  tags = local.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = [
            "batchoperations.s3.amazonaws.com",
            "s3.amazonaws.com",
          ]
        }
        Action = "sts:AssumeRole"
        Sid    = ""
      }
    ]
  })
}

resource "aws_iam_role_policy" "replication" {
  count = local.s3_replication_count

  name = "${local.s3_replication_name}-policy"
  role = aws_iam_role.replication[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:Get*",
          "s3:InitiateReplication",
          "s3:ListBucket",
          "s3:PutInventoryConfiguration",
        ]
        Effect = "Allow"
        Resource = [
          aws_s3_bucket.storage[0].arn,
          "${aws_s3_bucket.storage[0].arn}/*",
          aws_s3_bucket.backup[0].arn,
          "${aws_s3_bucket.backup[0].arn}/*",
          "arn:aws:s3:::cspace-service",
          "arn:aws:s3:::cspace-service/*",
        ]
      },
      {
        Action = [
          "s3:GetObjectVersionTagging",
          "s3:Put*",
          "s3:Replicate*",
        ]
        Effect   = "Allow"
        Resource = "${aws_s3_bucket.backup[0].arn}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:Put*"]
        Resource = ["arn:aws:s3:::cspace-service/*"]
      },
    ]
  })
}

resource "aws_s3_bucket_replication_configuration" "replication" {
  count = local.s3_replication_count

  bucket = aws_s3_bucket.storage[0].id
  role   = aws_iam_role.replication[0].arn

  rule {
    id     = local.s3_replication_name
    status = "Enabled"

    destination {
      bucket        = aws_s3_bucket.backup[0].arn
      storage_class = "GLACIER"
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.storage,
    aws_s3_bucket_versioning.backup,
  ]
}
