# Contributing To CatNest

Thank you for contributing to `BigBrainDevBros/CatNest`.

## Development Workflow

1. Follow the workspace conventions in `agents.md` and `../check.md`.
2. Build and test with SwiftPM on macOS:

```sh
swift build
swift test
python3 /Users/even/Desktop/GitHub/.github/scripts/check-compliance.py
```

3. Use lowercase filenames (except documented exemptions), Title Case headings, zero emojis in documentation, and strict commit messages (`type: word1 word2 word3`).
