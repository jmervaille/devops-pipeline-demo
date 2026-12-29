# Data ingestion: JSON files uploaded to incoming/ in the bucket are loaded into a DynamoDB
# table by a Lambda function. All resources are pay-per-use, so they cost nothing when idle.

data "aws_caller_identity" "current" {}

# The account ID only appears in the bucket name (S3 names are global); it is never stored in a file.
#trivy:ignore:AVD-AWS-0089 Access logging needs a second bucket; not worth it for a demo
#trivy:ignore:AVD-AWS-0132 SSE-S3 default encryption is enough for a demo; a CMK costs money
resource "aws_s3_bucket" "ingest" {
  bucket = "${var.project}-ingest-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_public_access_block" "ingest" {
  bucket                  = aws_s3_bucket.ingest.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "ingest" {
  bucket = aws_s3_bucket.ingest.id
  versioning_configuration {
    status = "Enabled"
  }
}

#trivy:ignore:AVD-AWS-0025 AWS-owned key encryption is enough for a demo; a CMK costs money
resource "aws_dynamodb_table" "records" {
  name         = "${var.project}-records"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  point_in_time_recovery {
    enabled = true
  }
}

data "archive_file" "ingest" {
  type        = "zip"
  source_dir  = "${path.module}/../../ingest_lambda"
  output_path = "${path.module}/ingest_lambda.zip"
  excludes    = ["__pycache__"]
}

#trivy:ignore:AVD-AWS-0017 CloudWatch default encryption is enough for a demo; a CMK costs money
resource "aws_cloudwatch_log_group" "ingest" {
  name              = "/aws/lambda/${var.project}-ingest"
  retention_in_days = 7
}

data "aws_iam_policy_document" "lambda_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ingest" {
  name               = "${var.project}-ingest-lambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_trust.json
}

data "aws_iam_policy_document" "ingest" {
  statement {
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.ingest.arn}/incoming/*"]
  }
  statement {
    actions   = ["dynamodb:BatchWriteItem", "dynamodb:PutItem"]
    resources = [aws_dynamodb_table.records.arn]
  }
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.ingest.arn}:*"]
  }
}

resource "aws_iam_role_policy" "ingest" {
  name   = "ingest"
  role   = aws_iam_role.ingest.id
  policy = data.aws_iam_policy_document.ingest.json
}

#trivy:ignore:AVD-AWS-0066 X-Ray tracing is not needed for a demo
resource "aws_lambda_function" "ingest" {
  function_name    = "${var.project}-ingest"
  role             = aws_iam_role.ingest.arn
  runtime          = "python3.13"
  handler          = "handler.handler"
  filename         = data.archive_file.ingest.output_path
  source_code_hash = data.archive_file.ingest.output_base64sha256
  timeout          = 60
  memory_size      = 128

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.records.name
    }
  }

  depends_on = [aws_cloudwatch_log_group.ingest, aws_iam_role_policy.ingest]
}

resource "aws_lambda_permission" "s3" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.ingest.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.ingest.arn
}

resource "aws_s3_bucket_notification" "ingest" {
  bucket = aws_s3_bucket.ingest.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.ingest.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "incoming/"
    filter_suffix       = ".json"
  }

  depends_on = [aws_lambda_permission.s3]
}

output "ingest_bucket" {
  value = aws_s3_bucket.ingest.id
}

output "records_table" {
  value = aws_dynamodb_table.records.name
}
