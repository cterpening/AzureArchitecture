const { readFileSync } = require("node:fs");
const { join } = require("node:path");
const { runInNewContext } = require("node:vm");
const { test } = require("node:test");
const assert = require("node:assert/strict");

const { definition } = JSON.parse(readFileSync(join(__dirname, "NormalizeOrder", "workflow.json")));
const action = definition.actions.Normalize_order;
const cases = [
  ["trim order identifier", { orderId: " R-14 ", quantity: 3 }, 200, { orderId: "R-14", quantity: 3 }],
  ["accept upper boundary", { orderId: "B", quantity: 1000 }, 200, { orderId: "B", quantity: 1000 }],
  ["reject blank identifier", { orderId: " ", quantity: 1 }, 422],
  ["reject numeric strings", { orderId: "A", quantity: "2" }, 422],
  ["reject fractional quantity", { orderId: "A", quantity: 1.5 }, 422],
  ["reject zero", { orderId: "A", quantity: 0 }, 422],
  ["reject oversized order", { orderId: "A", quantity: 1001 }, 422],
];

test("Standard request, inline trigger dependency and HTTP response are connected", () => {
  assert.equal(definition.triggers.request.inputs.method, "POST");
  assert.equal(action.type, "JavaScriptCode");
  assert.equal(action.inputs.explicitDependencies.includeTrigger, true);
  assert.deepEqual(definition.actions.Respond.runAfter, { Normalize_order: ["Succeeded"] });
  assert.equal(definition.actions.Respond.inputs.statusCode, "@outputs('Normalize_order')['status']");
  assert.equal(definition.actions.Respond.inputs.body, "@outputs('Normalize_order')['body']");
});

for (const [name, order, status, expected] of cases) {
  const body = expected || { error: "Supply an orderId and an integer quantity from 1 to 1000." };
  test(name, () => {
    const result = runInNewContext("(function () {\n" + action.inputs.code + "\n})()", {
      workflowContext: { trigger: { outputs: { body: order } } },
    }, { timeout: 1000 });
    assert.deepEqual(JSON.parse(JSON.stringify(result)), { status, body });
  });
  if (process.env.LOGIC_APP_CALLBACK_URL) {
    test("workflow host: " + name, async () => {
      const response = await fetch(process.env.LOGIC_APP_CALLBACK_URL, {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify(order), signal: AbortSignal.timeout(30000), redirect: "error",
      });
      assert.equal(response.status, status);
      assert.deepEqual(await response.json(), body);
    });
  }
}
