# BE-2A API smoke test notes

Set `BASE_URL` to the backend origin plus `/api/v1` and use an active Citizen JWT as `TOKEN`.

```sh
BASE_URL=http://localhost:8080/api/v1
TOKEN='<active-citizen-jwt>'
```

## Upload a report photo

Ask the backend for a scoped grant. Citizens use `REPORT_BEFORE`; team members use `ASSIGNMENT_AFTER` with their own valid assignment ID.

```sh
curl -X POST "$BASE_URL/storage/upload-grant" \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"purpose":"REPORT_BEFORE","contentType":"image/jpeg"}'
```

Upload the file bytes to the returned `signedUploadUrl` with the requested content type. Save the returned `publicPhotoUrl` for report submission. The backend calls Supabase with the service key in `apikey` only; keep that key server-side.

```sh
curl -X PUT '<signedUploadUrl-from-grant>' \
  -H 'Content-Type: image/jpeg' --data-binary @report.jpg
```

## Categories and report submission

```sh
curl "$BASE_URL/categories" -H "Authorization: Bearer $TOKEN"

curl -X POST "$BASE_URL/reports" \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"latitude":30.0444,"longitude":31.2357,"addressText":"Cairo","photoUrl":"<publicPhotoUrl-from-grant>","description":"Waste beside the road"}'
```

A successful submit returns `201` with `ANALYZED` when AI classification succeeds or `PENDING_AI` when it does not. `422 AREA_NOT_SERVED` means no active company/team area covers the coordinates; no report row is written.

## Edit or cancel before assignment

Use the `id` returned by report submission. `PATCH` accepts any subset of `latitude`, `longitude`, `addressText`, `photoUrl`, and `description`; changing coordinates reroutes the report and changing the photo reruns AI. `DELETE` changes the report to `CANCELLED`. Both operations require the owning active Citizen and a pre-assignment state.

```sh
curl -X PATCH "$BASE_URL/reports/<reportId>" \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"description":"Updated details"}'

curl -X DELETE "$BASE_URL/reports/<reportId>" \
  -H "Authorization: Bearer $TOKEN"
```

Run the backend suite from `backend` with `mvn -B test` (or the Maven wrapper/IDE Maven test goal).
