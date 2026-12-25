param(
  [ValidateSet("preview", "production")]
  [string]$Environment = "preview",
  [string]$Profile = "default",
  [string]$Region = "ap-south-1"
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

try {
  $templateJson = (Get-Content -LiteralPath $templatePath -Raw).Replace("preview", $Environment)
  $template = $templateJson | ConvertFrom-Json
  $template.Resources.ChatHandler.Properties.Code.ZipFile = Get-Content -LiteralPath $handlerPath -Raw
  $template.Resources.EventAuthorizer.Properties.Code.ZipFile = Get-Content -LiteralPath $authorizerPath -Raw
  $generatedJson = $template | ConvertTo-Json -Depth 100
  [System.IO.File]::WriteAllText($generatedPath, $generatedJson, [System.Text.UTF8Encoding]::new($false))

  $deployArgs = @("cloudformation", "deploy", "--stack-name", $stackName, "--template-file", $generatedPath, "--region", $Region, "--capabilities", "CAPABILITY_IAM", "--no-fail-on-empty-changeset", "--tags", "Product=indiananimeclub", "Environment=$Environment")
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

  $dnsArgs = @("appsync", "get-api", "--api-id", $eventsApiId, "--query", "api.dns", "--output", "json", "--region", $Region)
  if ($Profile) { $dnsArgs += @("--profile", $Profile) }
  $dns = (& aws @dnsArgs | ConvertFrom-Json)
  if ($LASTEXITCODE -ne 0) { throw "Could not read the AppSync Events endpoint hosts." }
  if (-not $dns.HTTP -or -not $dns.REALTIME) { throw "AppSync Events did not return HTTP and realtime hosts." }

  $opsArgs = @("cloudformation", "deploy", "--stack-name", $operationsStackName, "--template-file", $operationsTemplatePath, "--parameter-overrides", "Environment=$Environment", "ChatHandlerName=$chatHandlerName", "RestApiName=$restApiName", "--region", $Region, "--no-fail-on-empty-changeset", "--tags", "Product=indiananimeclub", "Environment=$Environment")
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
  Remove-Item -LiteralPath $generatedPath -Force -ErrorAction SilentlyContinue
}
