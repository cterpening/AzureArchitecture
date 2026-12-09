# Compile the actual C# expressions that APIM receives and exercise both rollout states.
$ErrorActionPreference = 'Stop'
$policyPath = Join-Path $PSScriptRoot '../model-routing-policy.xml'
$subscription = '10000000-0000-0000-0000-abcdef000044'
$policy = (Get-Content -Raw -LiteralPath $policyPath).Replace('__CANARY_SUBSCRIPTION__', $subscription)
[xml]$active = $policy.Replace('__CANARY_ENABLED__', 'true')
[xml]$staged = $policy.Replace('__CANARY_ENABLED__', 'false')
function Get-Expression([string]$policyExpression) {
    if (-not $policyExpression.StartsWith('@(') -or -not $policyExpression.EndsWith(')')) {
        throw "Expected a C# policy expression"
    }
    $policyExpression.Substring(2, $policyExpression.Length - 3)
}

$when = $active.SelectNodes('/policies/inbound/choose/when')
$guard = Get-Expression $when[0].GetAttribute('condition')
$selected = Get-Expression $when[1].GetAttribute('condition')
$disabled = Get-Expression $staged.SelectNodes('/policies/inbound/choose/when')[1].GetAttribute('condition')
$version = Get-Expression $when[1].SelectSingleNode('set-query-parameter/value').InnerText
$rejectStatus = $when[0].SelectSingleNode('return-response/set-status').GetAttribute('code')
$candidatePath = $when[1].SelectSingleNode('rewrite-uri').GetAttribute('template')

Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
public class RouteSubscription { public string Id; }
public class RouteUrl { public Dictionary<string, string> Query = new Dictionary<string, string>(); }
public class RouteRequest {
    public Dictionary<string, string> MatchedParameters = new Dictionary<string, string>();
    public RouteUrl OriginalUrl = new RouteUrl();
}
public class RouteContext {
    public RouteRequest Request = new RouteRequest();
    public RouteSubscription Subscription = new RouteSubscription();
}
public static class ModelRoutingContract {
    public static string Evaluate(bool enabled, string sub, string alias, string apiVersion) {
        var context = new RouteContext();
        context.Subscription.Id = sub;
        context.Request.MatchedParameters["deployment-id"] = alias;
        context.Request.OriginalUrl.Query["api-version"] = apiVersion;
        if ($guard) return "$rejectStatus";
        if (enabled ? ($selected) : ($disabled)) return "$($candidatePath)?api-version=" + ($version);
        return "/deployments/" + alias + "/chat/completions?api-version=" + apiVersion;
    }
}
"@

$apiVersion = '2024-10-21'
$primary = '/deployments/gpt-4o/chat/completions?api-version=2024-10-21'
$candidate = '/deployments/chat-candidate/chat/completions?api-version=2024-10-21'
$cases = @(
    @{ Enabled = $false; Id = $subscription; Alias = 'gpt-4o'; Expected = $primary }
    @{ Enabled = $true; Id = $subscription.ToUpperInvariant(); Alias = 'gpt-4o'; Expected = $candidate }
    @{ Enabled = $true; Id = 'other-subscription'; Alias = 'gpt-4o'; Expected = $primary }
    @{ Enabled = $true; Id = $subscription; Alias = 'chat-candidate'; Expected = '404' }
    @{ Enabled = $true; Id = 'other-subscription'; Alias = 'chat-candidate'; Expected = '404' }
    @{ Enabled = $false; Id = $subscription; Alias = 'unknown'; Expected = '404' }
)
foreach ($case in $cases) {
    $actual = [ModelRoutingContract]::Evaluate($case.Enabled, $case.Id, $case.Alias, $apiVersion)
    if ($actual -cne $case.Expected) { throw "Expected $($case.Expected), got $actual" }
}
Write-Output "Six staged, active and rejected routing cases passed."
