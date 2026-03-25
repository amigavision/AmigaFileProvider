# AmigaFileProvider Architecture

## Goal

Expose Amiga HDF/PFS content through a macOS File Provider extension so Finder can browse it like a folder.

## First milestones

1. Read HDF container metadata.
2. Parse RDB partition discovery.
3. Enumerate a PFS partition read-only.
4. Map that model into File Provider items and enumerators.

## Design notes

- `PFSCore` owns binary parsing and filesystem modeling.
- `PFSCLI` is the fastest way to debug parser work before Finder integration.
- `App/PFSFileProviderExtension` will stay thin and depend on `PFSCore`.
- Read-only support comes first. Writes can come later if the on-disk model is solid.
