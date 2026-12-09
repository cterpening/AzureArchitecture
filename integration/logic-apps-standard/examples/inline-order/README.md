# Test inline JavaScript on a Logic Apps Standard host

This stateless HTTP workflow reads an order from the Request trigger, validates its quantity, trims its identifier and returns the result. It uses built-in operations and synthetic data. The same tests run the exact JavaScript embedded in the deployable workflow and can also exercise its signed HTTP callback. [Workflow definition](NormalizeOrder/workflow.json) · [Test cases](test-workflow.cjs)

## Run locally

Use Azurite, Azure Functions Core Tools 4 and the .NET 8 in-process prerequisites for the Logic Apps Standard extension. From this example directory, copy `local.settings.example.json` to `local.settings.json`. Start Azurite on its normal loopback ports in a separate terminal. Put the Node version to evaluate first on the host process's PATH. Run `func start --port 7071` and wait for the host to report `NormalizeOrder`. The first start downloads the Microsoft workflow extension bundle. [Microsoft local development guide](https://learn.microsoft.com/en-us/azure/logic-apps/create-standard-workflows-visual-studio-code)

In another PowerShell window, run the following from this directory. The signed callback is a credential. The test reads it from the process environment.

```powershell
$base = 'http://localhost:7071/runtime/webhooks/workflow/api/management/workflows/NormalizeOrder'
$callback = Invoke-RestMethod -Method Post -Uri "$base/triggers/request/listCallbackUrl?api-version=2020-05-01-preview"
$env:LOGIC_APP_CALLBACK_URL = $callback.value
try {
    node --test test-workflow.cjs
} finally {
    Remove-Item Env:LOGIC_APP_CALLBACK_URL -ErrorAction SilentlyContinue
}
```

Without the callback variable, the runner checks workflow wiring and seven input cases directly. With a callback, it repeats all seven through the actual Request, inline action and Response. A valid order returns HTTP 200. A blank identifier, fractional or out-of-range quantity, or numeric string returns 422. Stop the host and Azurite when finished.

## December 9 compatibility results

On Windows, Core Tools 4.17.0 selected its bundled in-process .NET 8 host 4.9.0 (Functions runtime 4.852.200.26454), with workflow bundle 1.194.47. All 15 checks passed with Node 18.20.8 and again with 22.24.0. With Node 24.18.1 the host registered the workflow, but its JavaScript worker rejected the Node version and the HTTP test timed out. Checking only host startup or JavaScript syntax would miss this failure.

For a deployed app, compare the existing and candidate Windows settings on a separate Standard app using representative workflows and connectors. Run these synthetic checks against that app's generated callback, then verify your own workflows and run history. Microsoft documents the Windows site setting and the inline action's language version separately. The local tests cover the runtime versions above. [Standard host settings](https://learn.microsoft.com/en-us/azure/logic-apps/edit-app-settings-host-settings) · [Inline action runtime](https://learn.microsoft.com/en-us/azure/logic-apps/add-run-javascript)
