# Remote TPV API v1

This document defines the first Central-to-store remote TPV contract. The
store server remains authoritative for store data. Central authenticates the
browser user, checks the client/store grant, and relays an authorized request
over the authenticated device channel.

## Browser routes

The browser API is rooted at `/{clientAlias}/api/remote-tpv/v1`. The store-side
path carried inside the bridge is `/api/remote-tpv/v1/...`; the client prefix is
never forwarded to the store.

Release 1 uses JSON for resource responses and base64-encoded bytes for binary
request and response bodies. Resource collections use bounded `limit` and
`offset` pagination with deterministic ID ordering. Date ranges are half-open,
`[from, to)`, in the selected store account timezone unless a resource section
defines calendar-date behavior explicitly.

## Bootstrap and polling

`GET /api/remote-tpv/v1/bootstrap` returns the authenticated user/store scope,
non-sensitive store and company metadata, account-day settings, protocol
capabilities, and the initial resource revisions. The store response never
includes Central session or CSRF values, payment credentials, API keys, or
other terminal secrets. The browser must use the Central session endpoints for
browser authentication.

`GET /api/remote-tpv/v1/revisions` returns the revisions visible to the current
permissions. The current resource keys are `tables`, `catalog`, `invoices`,
`reports`, `sales`, and `dashboard`; each value contains an opaque `revision`
and an `available` flag. Revisions combine the durable `SyncLedger` watermark
when available with aggregate table/change-log signatures. Older store
databases without those optional sync tables continue to return deterministic
table-derived revisions. The recommended initial polling interval is three
seconds while the tables view is visible. Both endpoints return an `ETag` and
an empty `304 Not Modified` response when `If-None-Match` matches.

The Central relay selects the authenticated session's fixed store. A
`storeId` query value cannot switch that session to another granted store; the
browser must authenticate or establish a session for the desired store.

## Table state

`GET /api/remote-tpv/v1/table-state` returns a read-only operational snapshot
for the selected store. The paged `data` entries contain the native table row,
its dining area and applicable layout when available, the table's current order
when `CurrentOrder` or `CurrentOrderId` points to one, and that order's
articles. The response also includes sorted `diningAreas` and `layouts` lists.

`limit` is capped at 500 and `offset` is bounded to the result count. The
optional `areaId` query value filters both the table page and the related area
metadata. Tables, orders, and articles are ordered by their numeric `ID`; an
article is included only when it belongs to the table's current order. The
endpoint requires `remote_tpv.access` and `tables.read`, and supports `ETag`
and `304 Not Modified` like the other read-only resources.

## Invoices

`GET /api/remote-tpv/v1/invoices` returns a paged, read-only list of native
invoice rows for the selected store. `startDate` and `endDate` are required
calendar dates in `YYYY-MM-DD` format and are inclusive, matching the native
invoice history query. Optional filters are `invoiceNumber` (case-insensitive
substring), `status`, and `paymentMethod`. Status values are `proforma`,
`issued`, `paid`, `refunded`, `anulled`, `refundPartial`, `refundTotal`, and
`substituted`; `refunded` includes all three refund statuses. Payment methods
accept the native names `cash`, `card`, `transfer`, `check`, `prepaid`,
`glovo`, `bizum`, `cashlogy`, `tip`, and `credit`, or their numeric types
`0` through `9`. `limit` defaults to 100 and is capped at 500; `offset` is
bounded to the matching invoice count. The response includes `data`, the date
range, `totalCount`, `offset`, `limit`, and `morePages`.

The endpoint requires `remote_tpv.access` and either `invoices.read` or
`invoices.export`. Responses support `ETag` and `304 Not Modified`. Invoice
number and filter values are matched using parameterized store queries.

`GET /api/remote-tpv/v1/invoices/{id}` returns the native invoice row and
related read-only rows: invoice items with nested modifiers, taxes, payments,
and invoice relations. The endpoint uses the same invoice permission and
returns `400` for a malformed ID or `404` when the invoice does not exist.
Detail responses support `ETag` and `304 Not Modified`; payment, PDF, and
export-specific endpoints remain separate work.

## Reports

Read-only X and Z report snapshots are available at:

```text
GET /api/remote-tpv/v1/reports/x?startDate=YYYY-MM-DD&endDate=YYYY-MM-DD
GET /api/remote-tpv/v1/reports/z?startDate=YYYY-MM-DD&endDate=YYYY-MM-DD
```

Both endpoints require `remote_tpv.access` and either `reports.read` or
`reports.export`. Dates are date-only and inclusive for the report period.
Optional scope parameters are `terminalId`, `operatorId`, and positive integer
`turn`. Omitted terminal and turn scopes include all terminals and turns.

The response has `reportType`, `startDate`, `endDate`, `readOnly: true`, and a
`report` snapshot containing the native sales, refund, tax, payment, ticket,
and item totals. X snapshots omit ticket boundaries and cash-drawer fields.
When the end date is today, an X snapshot ends at the current time; otherwise
the requested period is used. Report generation never inserts into
`ZReports`, records a report sync event, closes a report, or prints.

Report responses include an `ETag` and support `If-None-Match` with `304 Not
Modified`. The existing response-size limit applies.

## Bridge messages

Central sends `remote_tpv_http_request`:

```json
{
  "type": "remote_tpv_http_request",
  "version": 1,
  "requestId": "remote-tpv-request-id",
  "method": "GET",
  "path": "/api/remote-tpv/v1/tables",
  "query": "areaId=2",
  "headers": {
    "accept": "application/json",
    "if-none-match": "\"tables-7\""
  },
  "bodyBase64": "",
  "authContext": {
    "userId": "user-1",
    "displayName": "Remote Admin",
    "clientId": "client-1",
    "storeId": "store-1",
    "sessionId": "session-1",
    "correlationId": "correlation-1",
    "permissions": ["remote_tpv.access", "tables.read"]
  }
}
```

The store replies with `remote_tpv_http_response`:

```json
{
  "type": "remote_tpv_http_response",
  "version": 1,
  "requestId": "remote-tpv-request-id",
  "statusCode": 200,
  "headers": {
    "content-type": "application/json; charset=utf-8",
    "etag": "\"tables-7\""
  },
  "bodyBase64": "eyJkYXRhIjpbXX0="
}
```

Only `Accept`, `Content-Type`, `If-Match`, `If-None-Match`,
`Idempotency-Key`, and correlation metadata cross the bridge. Browser
`Authorization`, `Cookie`, `Set-Cookie`, and credentials never do. Response
headers are limited to cache, content, entity-tag, location, and no-sniff
metadata.

## Errors and status codes

JSON errors use this envelope:

```json
{
  "error": {
    "code": "store_server_unavailable",
    "message": "No compatible store server is connected."
  }
}
```

The API uses `400` for malformed requests, `401` for missing or expired
browser sessions, `403` for denied grants or direct store access, `404` for
unknown resources, `409` for idempotency conflicts, `412` for failed
`If-Match`, `413` for body limits, `503` when the selected store is offline, and
`504` when the store request times out. `304 Not Modified` has an empty body.

The current release is read-only for tables, invoices, reports, sales, and
dashboard data. Catalog mutations will require a permission, `If-Match` for
updates/deletes, and `Idempotency-Key` for creates.