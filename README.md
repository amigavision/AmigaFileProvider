# AmigaFileProvider

Prototype macOS File Provider support for browsing Amiga HDF/PFS volumes as folders in Finder.

## Planned structure

- `Sources/PFSCore`: binary parsing and filesystem model
- `Sources/PFSCLI`: local inspection tool for HDF/PFS images
- `App/PFSPreviewApp`: future containing app for the File Provider extension
- `App/PFSFileProviderExtension`: future Finder integration target
- `Fixtures`: sample disk images and golden outputs
- `Docs`: reverse-engineering and design notes

## Current status

The repo is scaffolded for the first backend milestone: open an image, inspect container metadata, and grow toward RDB and PFS parsing.
