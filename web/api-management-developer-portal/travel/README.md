# A versioned JSON API for a legacy travel booking service

`POST /travel/v1/bookings` accepts a JSON itinerary and calls the existing travel company's SOAP 1.1 booking operation. API Management creates a segment-based version set, publishes the OpenAPI definition and translates the request and confirmation with a gateway policy. Existing SOAP clients can continue to use the same legacy service. [Migrate a travel web app with API Management](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/apps/apim-api-scenario)

## Configure the backend

Set `travel_booking` in either Terraform variant or `travelBooking` in either Bicep variant to the object in `config.example.json`. Supply the full fixed HTTPS SOAP endpoint and its Microsoft Entra token audience. The API requires an APIM subscription. Enable a subscription scoped to the API or a product containing it. Grant the APIM instance's system-assigned identity the booking operation's application role on the legacy backend. The backend must validate its token issuer, audience, principal and role. A gateway with private connectivity is needed for an internal SOAP service.

If the existing system uses a different WSDL, align the operation namespace, action, request and response element names in `policy.xml` with the deployed contract. The sample backend accepts `SubmitBooking` in `urn:contoso:travel:booking:v1` and receives the client booking ID in `ClientReference`. The backend should record each client reference atomically with its booking and return the same confirmation for an identical retry. It should reject a reference reused for a different itinerary. That behavior belongs to the booking service. The gateway performs one outbound request per accepted API call.

## Send a booking

```sh
curl -i "https://<gateway>.azure-api.net/travel/v1/bookings" \
  -H "Ocp-Apim-Subscription-Key: $TRAVEL_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"bookingId":"TRIP-42","origin":"JFK","destination":"LHR","departureDate":"2027-03-21","passengers":2}'
```

Airport codes must contain three uppercase letters, departure must be a calendar date, route endpoints must differ, and passenger count must be 1–9. The legacy service receives the SOAP action `urn:contoso:travel:SubmitBooking`. The response must contain the same client reference, a valid locator, an integer amount in cents and a three-letter currency code. A confirmed example returns HTTP 200 with the following body.

```json
{"bookingId":"TRIP-42","confirmation":"CNF-607","totalCents":45990,"currency":"USD"}
```

Invalid input returns HTTP 400 before contacting the service. An upstream HTTP error, timeout, SOAP fault, malformed XML or mismatched client reference returns HTTP 502 with an empty body. Only the transformed SOAP payload, SOAP headers and managed-identity authentication are sent to the legacy endpoint.

## Verify the migration

Run `python tests/test_booking.py` with Python 3 and PowerShell 7. The test starts a loopback HTTP gateway and SOAP service, compiles the C# transformation blocks directly from the shipped policy, and checks the full SOAP request and JSON receipt. Four invalid requests and an unknown API version leave the backend untouched. Four distinct downstream errors return the public error response. Run `python tests/validate.py --bicep <bicep>` to evaluate both configured Bicep templates, and `terraform test` in each initialized Terraform variant.

In an Azure test subscription, publish the versioned API, grant the legacy application role to the gateway identity and submit a disposable booking. Compare the SOAP request, backend record and JSON confirmation. Verify subscription enforcement, network access, the backend's Entra checks and a controlled upstream fault. The scenario covers the booking operation. The source architecture also describes UI migration, rollout and coexistence of broader services.
