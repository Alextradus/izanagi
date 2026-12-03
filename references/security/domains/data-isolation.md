# Domain: data-isolation

## When it applies

The project holds data of several users or tenants in shared stores, caches, search indexes, files or analytics, or exports, imports, backs up, migrates or deletes that data.

## Classes

- `missing-owner-check` **Missing tenant or owner check.** A query, a cache key or a file path selects a record by its identifier alone, without the tenant or the owner of the caller.
- `alternate-reader` **Alternate reader of the data.** Logs, traces, analytics, search results or an admin export show data that the main access path would refuse to the same reader.
- `signed-reference-overreach` **Shared link reaches too much.** A signed URL, an object link or a share token is guessable, long-lived, or grants more than the one object it was made for.
- `enumeration-oracle` **Enumeration oracle.** A different answer, error or timing tells whether a record, an account or a value exists for a caller who may not read it.
- `export-scope` **Export or backup beyond its scope.** An export, a backup or a bulk job includes records of other tenants, or deleted records.
- `import-authority` **Import or restore with extra authority.** An import or a restore writes owner, role or tenant fields from its input instead of from the caller.
- `soft-delete-bypass` **Deleted data still reachable.** A soft-deleted or expired record stays reachable through another query, a cache, an index or a derived copy.
- `stale-authorization` **Stale authorization.** A permission removed from a user still applies through a cached decision, a long-lived token or a copy made before the removal.
