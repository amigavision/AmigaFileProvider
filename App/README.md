# App Targets

Minimal real Finder/File Provider scaffolding for the Amiga PFS prototype.

## What is here

- `PFSHostApp`: sandboxed macOS host app that stores a security-scoped bookmark for an HDF in a shared app group and installs/removes the File Provider domain.
- `PFSFileProviderExtension`: minimal replicated File Provider extension that:
  - resolves the shared HDF bookmark,
  - loads the selected partition through `PFSCore`,
  - enumerates root entries into Finder-visible File Provider items.
- `AmigaFileProvider.xcodeproj`: hand-authored Xcode project so the app and extension can be opened directly in Xcode even before XcodeGen is installed.
- `AmigaFileProvider.xcworkspace`: matching workspace wrapper for the hand-authored project.
- `xcshareddata/xcschemes/PFSHostApp.xcscheme`: shared launchable host-app scheme so the workspace opens with a runnable target.
- `project.yml`: XcodeGen project spec for generating a proper Xcode project once full Xcode is available.

## Current limitations

- This machine only has Command Line Tools, not full Xcode, so the app/extension cannot be built end-to-end here.
- Enumeration is root-only for now.
- `fetchContents` is still stubbed.
- Drawers are surfaced as folders, but child enumeration is not implemented yet.

## Next step with Xcode

1. Install full Xcode.
2. Open `AmigaFileProvider.xcworkspace` in Xcode and let Xcode resolve the local Swift package.
3. Set signing and the app group entitlement on both targets.
4. Build and run `PFSHostApp`.
5. Choose the HDF, save the bookmark, and install the domain.

## Optional regeneration path

If you prefer to regenerate the project instead of using the checked-in one:

1. Install XcodeGen.
2. From `App/`, run:

```bash
xcodegen generate
```

3. Open the generated project in Xcode.
