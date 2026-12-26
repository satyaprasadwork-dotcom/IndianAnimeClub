# Indian Anime Club live chat backend

This is a separately deployed IAC chat service adapted from the USA Anime Club implementation. It uses its own AWS CloudFormation stack, DynamoDB table, private media bucket, AppSync Events API, session secrets, and moderator secret. The IAC site never points to the USA Anime Club API.

## Components

- API Gateway REST API and Python Lambda for guest sessions, profiles, rooms, invites, messages, reactions, reports, presence, data export/deletion, media grants, and moderator review.
- AppSync Events and a Lambda authorizer for live room events.
- DynamoDB for chat state and a private S3 bucket for attachments.
- EventBridge expiry sweep, WAF rate limit, API throttling, and CloudWatch dashboard/alarms.

All chat messages and attachments are removed 12 hours after they are sent. Reports last up to 30 days, private invites 7 days, and presence expires after 90 seconds without a heartbeat. Guest session tokens may remain valid for up to 12 months. Profile, membership, and room lifetime is not time limited; guests can use the chat privacy page to export or delete their data.

## Deploying a separate stack

Prerequisites: AWS CLI configured for the IAC AWS account and region, and PowerShell 7 or Windows PowerShell. This repository does not contain AWS credentials.

From the repository root, deploy a preview stack first:

    powershell -ExecutionPolicy Bypass -File .\scripts\deploy-iac-chat-backend.ps1 -Environment preview -Profile YOUR_AWS_PROFILE -Region ap-south-1

The script creates a temporary private S3 staging bucket for the generated template (the inline Lambda source exceeds CloudFormation's direct template-size limit). It enables encryption, blocks public access, requires TLS, and removes the bucket after deployment.

The script creates the indiananimeclub-chat-preview stack and its separate operations stack, then writes public API endpoint values to chat/config.js. Review that file and commit it to the same branch before publishing the static frontend. It contains endpoint identifiers only; do not put moderator or session secrets in it.

Before deployment, the script verifies that both Lambda handler settings match the source entrypoint, then supplies a unique release ID. CloudFormation publishes immutable versions for the chat handler and AppSync authorizer, and the API, expiry sweep, and AppSync Events configuration invoke stable `live` aliases. Production requests keep using the last published version while an update prepares the next release. The chat name form stays disabled until backend startup succeeds and exposes a retry button when connection fails.

For a production deployment, run the script with -Environment production after reviewing the preview deployment. The production stack uses distinct resource names and secrets. The script does not deploy the website or modify Hostinger/GitHub Pages settings.

For production, pass the CloudFormation execution role ARN to `-CloudFormationRoleArn`, for example `arn:aws:iam::<ACCOUNT_ID>:role/indiananimeclub-chat-production-cloudformation-execution`. That role trusts only CloudFormation requests for the IAC production chat and monitoring stacks and remains in place for future stack updates. Its policy scopes resources where AWS exposes resource-level controls. The role also needs `lambda:PublishVersion`, `lambda:CreateAlias`, `lambda:UpdateAlias`, `lambda:DeleteAlias`, `lambda:GetAlias`, `lambda:ListAliases`, and `lambda:ListVersionsByFunction` scoped to `arn:aws:lambda:ap-south-1:<ACCOUNT_ID>:function:indiananimeclub-production-*`.

## Moderator access

The moderator page is /chat/moderation/. It asks for the moderator key stored in AWS Secrets Manager under the stack output ModeratorSecretArn. Share that key only with trusted moderators and do not put it in source control. The console supports reviewing reports and removing a message or dismissing a report.

## Frontend configuration

The deployment script writes window.IAC_CHAT_CONFIG in chat/config.js with the API URL, AppSync Events API ID/hosts, and region. These values are public client configuration. A blank file means the backend has not been provisioned yet; the chat UI reports that service configuration is missing.

## Isolation

The stack has an independent data table and media bucket and the handler allows the canonical https://indiananimeclub.com origin. Separate deployments prevent accidental room and attachment sharing with USA Anime Club.

## Template validation

The CloudFormation Guard rules in `guard-rules/` check S3 public access, encryption, TLS-only requests, and retention of chat data and signing secrets. Validate the source template with cfn-lint and cfn-guard before deployment:

    cfn-lint chat-backend/template.json
    cfn-guard validate --rules chat-backend/guard-rules --data chat-backend/template.json

## Storage lifecycle and protection

The production chat table, attachment bucket, and both signing secrets use CloudFormation Retain policies so a stack deletion or replacement cannot silently remove chat data or invalidate guest sessions. S3 public access is blocked and a bucket policy denies requests over HTTP. S3 versioning intentionally remains disabled because the chat expiry and privacy deletion workflows remove attachment objects; versioning without a noncurrent-version lifecycle would preserve deleted media.



## Public homepage chat preview

The unauthenticated `GET /api/public-preview` route returns only the current online count and up to three recent Global Chat text messages. It omits display names, attachments, and message IDs. The existing WAF rate limit protects the public read route; message expiry follows the Global Chat 12-hour retention period.
