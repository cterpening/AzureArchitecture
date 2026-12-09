# Approved subscription requests

Keep one JSON file per approved request. The filename must match the request ID. Use this directory on a protected branch in the platform repository, with platform code ownership on requests, policy and the deployment workflow. Keep previously fulfilled requests here so the validation job can detect collisions and changes to subscription bindings. The synthetic examples live in `../fixtures/approved/`.
