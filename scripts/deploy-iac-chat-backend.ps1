param(
  [ValidateSet("preview", "production")]
  [string]$Environment = "preview",
  [string]$Profile = "default",
  [string]$Region = "ap-south-1",
  [string]$CloudFormationRoleArn = ""
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$templatePath = Join-Path $projectRoot "chat-backend\template.json"
$operationsTemplatePath = Join-Path $projectRoot "chat-backend\operations-template.json"
$handlerPath = Join-Path $projectRoot "chat-backend\handler.py"
$authorizerPath = Join-Path $projectRoot "chat-backend\authorizer.py"
$configPath = Join-Path $projectRoot "chat\config.js"
$generatedPath = Join-Path $env:TEMP ("iac-chat-template-" + [guid]::NewGuid().ToString("N") + ".json")
$stackName = "indiananimeclub-chat-$Environment"
$operationsStackName = "indiananimeclub-chat-operations-$Environment"
$stagingBucket = $null
$stagingBucketCreated = $false

try {
  $templateJson = (Get-Content -LiteralPath $templatePath -Raw).Replace("preview", $Environment)
  $template = $templateJson | ConvertFrom-Json
  $handlerSource = Get-Content -LiteralPath $handlerPath -Raw
  $authorizerSource = Get-Content -LiteralPath $authorizerPath -Raw
  if ($template.Resources.ChatHandler.Properties.Handler -ne "index.lambda_handler" -or $handlerSource -notmatch '(?m)^def lambda_handler\(') {
    throw "ChatHandler must use index.lambda_handler and handler.py must define lambda_handler."
  }
  if ($template.Resources.EventAuthorizer.Properties.Handler -ne "index.lambda_handler" -or $authorizerSource -notmatch '(?m)^def lambda_handler\(') {
    throw "EventAuthorizer must use index.lambda_handler and authorizer.py must define lambda_handler."
  }
  $chatReleaseId = "iac-" + [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
  $template.Resources.ChatHandler.Properties.Code.ZipFile = $handlerSource
  $template.Resources.EventAuthorizer.Properties.Code.ZipFile = $authorizerSource
  $generatedJson = $template | ConvertTo-Json -Depth 100
  [System.IO.File]::WriteAllText($generatedPath, $generatedJson, [System.Text.UTF8Encoding]::new($false))

  # Inline Lambda source makes the generated template larger than CloudFormation's 51,200-byte direct body limit.
  $identityArgs = @("sts", "get-caller-identity", "--query", "Account", "--output", "text", "--region", $Region)
  if ($Profile) { $identityArgs += @("--profile", $Profile) }
  $accountId = (& aws @identityArgs).Trim()
  if ($LASTEXITCODE -ne 0 -or -not $accountId) { throw "Could not determine the AWS account for the temporary template bucket." }

  $stagingBucket = ("iac-chat-cfn-$Environment-$accountId-" + [guid]::NewGuid().ToString("N").Substring(0, 12)).ToLowerInvariant()
  $createBucketArgs = @("s3api", "create-bucket", "--bucket", $stagingBucket, "--region", $Region)
  if ($Region -ne "us-east-1") { $createBucketArgs += @("--create-bucket-configuration", "LocationConstraint=$Region") }
  if ($Profile) { $createBucketArgs += @("--profile", $Profile) }
  & aws @createBucketArgs | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Could not create the private CloudFormation template staging bucket." }
  $stagingBucketCreated = $true

  $publicBlockArgs = @("s3api", "put-public-access-block", "--bucket", $stagingBucket, "--public-access-block-configuration", "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true", "--region", $Region)
  if ($Profile) { $publicBlockArgs += @("--profile", $Profile) }
  & aws @publicBlockArgs | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Could not block public access on the staging bucket." }

  $encryptionJson = @{ Rules = @(@{ ApplyServerSideEncryptionByDefault = @{ SSEAlgorithm = "AES256" } }) } | ConvertTo-Json -Depth 10 -Compress
  $encryptionArgs = @("s3api", "put-bucket-encryption", "--bucket", $stagingBucket, "--server-side-encryption-configuration", $encryptionJson, "--region", $Region)
  if ($Profile) { $encryptionArgs += @("--profile", $Profile) }
  & aws @encryptionArgs | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Could not encrypt the staging bucket." }

  $stagingPolicyJson = @{
    Version = "2012-10-17"
    Statement = @(@{
      Sid = "DenyInsecureTransport"
      Effect = "Deny"
      Principal = "*"
      Action = "s3:*"
      Resource = @("arn:aws:s3:::$stagingBucket", "arn:aws:s3:::$stagingBucket/*")
      Condition = @{ Bool = @{ "aws:SecureTransport" = "false" } }
    })
  } | ConvertTo-Json -Depth 10 -Compress
  $policyArgs = @("s3api", "put-bucket-policy", "--bucket", $stagingBucket, "--policy", $stagingPolicyJson, "--region", $Region)
  if ($Profile) { $policyArgs += @("--profile", $Profile) }
  & aws @policyArgs | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Could not require TLS on the staging bucket." }

  $deployArgs = @("cloudformation", "deploy", "--stack-name", $stackName, "--template-file", $generatedPath, "--s3-bucket", $stagingBucket, "--parameter-overrides", "ChatReleaseId=$chatReleaseId", "--region", $Region, "--capabilities", "CAPABILITY_IAM", "--no-fail-on-empty-changeset", "--tags", "Product=indiananimeclub", "Environment=$Environment")
  if ($CloudFormationRoleArn) { $deployArgs += @("--role-arn", $CloudFormationRoleArn) }
  if ($Profile) { $deployArgs += @("--profile", $Profile) }
  & aws @deployArgs
  if ($LASTEXITCODE -ne 0) { throw "IAC chat CloudFormation deployment failed." }

  $describeArgs = @("cloudformation", "describe-stacks", "--stack-name", $stackName, "--query", "Stacks[0].Outputs", "--output", "json", "--region", $Region)
  if ($Profile) { $describeArgs += @("--profile", $Profile) }
  $outputs = (& aws @describeArgs | ConvertFrom-Json)
  if ($LASTEXITCODE -ne 0) { throw "Could not read the IAC chat stack outputs." }
  $apiUrl = ($outputs | Where-Object OutputKey -eq "ChatApiUrl").OutputValue
  $eventsApiId = ($outputs | Where-Object OutputKey -eq "EventsApiId").OutputValue
  $restApiName = ($outputs | Where-Object OutputKey -eq "RestApiName").OutputValue
  $chatHandlerName = ($outputs | Where-Object OutputKey -eq "ChatHandlerName").OutputValue
  if (-not $apiUrl -or -not $eventsApiId -or -not $restApiName -or -not $chatHandlerName) { throw "The IAC chat stack did not return expected outputs." }

  # Confirm API Gateway can invoke the deployed Lambda before reporting success.
  # GET /api/profile without a guest token is read-only and must return 401.
  $smokeClient = [System.Net.Http.HttpClient]::new()
  try {
    $smokeClient.Timeout = [TimeSpan]::FromSeconds(15)
    $smokeResponse = $smokeClient.GetAsync(($apiUrl.TrimEnd('/') + "/api/profile")).GetAwaiter().GetResult()
    try {
      $smokeStatus = [int]$smokeResponse.StatusCode
    }
    finally {
      $smokeResponse.Dispose()
    }
  }
  catch {
    throw "The IAC chat runtime smoke check could not reach the profile endpoint: $($_.Exception.Message)"
  }
  finally {
    $smokeClient.Dispose()
  }
  if ($smokeStatus -ne 401) { throw "The IAC chat runtime smoke check expected HTTP 401 without a guest token but received HTTP $smokeStatus." }
  Write-Output "IAC chat runtime smoke check passed (unauthenticated profile request returned HTTP 401)."

  $dnsArgs = @("appsync", "get-api", "--api-id", $eventsApiId, "--query", "api.dns", "--output", "json", "--region", $Region)
  if ($Profile) { $dnsArgs += @("--profile", $Profile) }
  $dns = (& aws @dnsArgs | ConvertFrom-Json)
  if ($LASTEXITCODE -ne 0) { throw "Could not read the AppSync Events endpoint hosts." }
  if (-not $dns.HTTP -or -not $dns.REALTIME) { throw "AppSync Events did not return HTTP and realtime hosts." }

  $opsArgs = @("cloudformation", "deploy", "--stack-name", $operationsStackName, "--template-file", $operationsTemplatePath, "--parameter-overrides", "Environment=$Environment", "ChatHandlerName=$chatHandlerName", "RestApiName=$restApiName", "--region", $Region, "--no-fail-on-empty-changeset", "--tags", "Product=indiananimeclub", "Environment=$Environment")
  if ($CloudFormationRoleArn) { $opsArgs += @("--role-arn", $CloudFormationRoleArn) }
  if ($Profile) { $opsArgs += @("--profile", $Profile) }
  & aws @opsArgs
  if ($LASTEXITCODE -ne 0) { throw "IAC chat monitoring stack deployment failed." }

  $configContent = @"
window.IAC_CHAT_CONFIG = {
  chatApiUrl: "$apiUrl",
  eventsApiId: "$eventsApiId",
  eventsApiHttpHost: "$($dns.HTTP)",
  eventsApiRealtimeHost: "$($dns.REALTIME)",
  region: "$Region"
};
"@
  [System.IO.File]::WriteAllText($configPath, $configContent, [System.Text.UTF8Encoding]::new($false))
  Write-Output "$Environment IAC chat backend and monitoring stack are ready."
  Write-Output "Public client config written to chat/config.js. Review and commit it to deploy the frontend."
  Write-Output "Chat API: $apiUrl"
}
finally {
  if ($stagingBucketCreated -and $stagingBucket) {
    $cleanupArgs = @("s3", "rb", "s3://$stagingBucket", "--force", "--region", $Region)
    if ($Profile) { $cleanupArgs += @("--profile", $Profile) }
    & aws @cleanupArgs | Out-Null
  }
  Remove-Item -LiteralPath $generatedPath -Force -ErrorAction SilentlyContinue
}

