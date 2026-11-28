# central

A new Flutter project.

## TPV Mode 4 / Control synchronization

Deploy compatible Central, Mode 4 TPV and Control builds together. The protected
restaurant graph (`RestaurantTable`, `RestaurantSubTable`, `TableOrder`,
`OrderArticle`) uses capture protocol version 1; do not mix legacy writers with an
enrolled capture producer.

### Article providers

`Providers` and `ArticleProviders` are shared reference data. Central accepts
their initial uploads and incremental changes from Mode 4 TPVs and Control,
replicates them to the client master and eligible store/Control replicas, and
includes them in restores with `Articles` and `Providers` before assignments.
The bundled client schema creates these tables in new databases; normal schema
validation also creates them when an existing database is opened after upgrade.
`ProvidersConfig` remains terminal-local and is not synchronized.

Deploy the updated Central build together with the updated TPV/Control builds;
older Central builds reject provider changes because the tables are not in
their sync allowlist.

### Capture contract

- The TPV captures fresh, complete raw rows in a consistent transaction and
  persists an immutable outbox before sending anything. Annulled and archived
  rows are part of database state, not filtered UI snapshots.
- `live_state_capture_begin`, `live_state_capture_chunk` and
  `live_state_capture_commit` share a persistent source database identity,
  request UUID, decimal-string revision/predecessor and payload hash.
- A complete `store` baseline must precede `roots` captures. A store descriptor's
  `rootTableIds` must exactly list its captured `RestaurantTable` IDs; a roots
  descriptor lists the complete replacement scope, including deleted roots.
- Chunk hashes cover exact UTF-8 `recordsJson` bytes. Descriptor hashes cover
  recursively key-sorted JSON without `type` or `payloadHash`. SQL numeric-string
  IDs are normalized without converting opaque textual identifiers.
- Only the final matching committed/duplicate ACK retires a capture. Central
  commits replacement rows, receipt and cursor atomically. Old exact receipts
  are idempotent; unknown revisions, conflicting identities and retired epochs
  fail closed.
- After enrollment, protected legacy writes are fenced. Central projects
  committed changes to Control through ordered `data_sync` batches, with
  child-first deletes and parent-first upserts, rather than filtered table
  snapshots.

### Restore and recovery

Control restores negotiate `supportsRestoreReadCut`. Central pins the restore
image; Control drains its pre-cut queue before acknowledging `restore_read_cut`,
then applies restore rows and replays post-cut changes. This barrier does not
change manual/Mode 4 restore buffering behavior.

An explicit operator overwrite is required for source identity rollback or
replacement. First verify `live_state_capture_capabilities`; only a matching
supported version-1 response permits a `central_overwrite_request` with
`liveStateCaptureReset: true` and all four protected tables. A matching
`central_overwrite_ready` authorizes a new source identity and complete baseline.
The previous graph remains intact until that baseline commits, including first
enrollment and interrupted resets. Do not manually delete capture metadata or
use a timestamp as a recovery revision.

Control pinned restores currently have limits of 100,000 rows / 64 MiB; pending
live replay is also bounded and fails explicitly on overflow. Automated tests
cover protocol and SQL-adapter behavior, but do not replace real SQL Server,
disconnect/restart and UI-load validation before rollout.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
