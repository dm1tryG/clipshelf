# Contributing

Feel free to open issues and pull requests. Bug reports, ideas and small fixes are all welcome.

## Issues

- Say what you did, what you expected, and what happened.
- Add your macOS version and a screenshot or GIF if it helps.

## Pull requests

1. Fork the repo and make a branch.
2. Build and run the tests:

   ```bash
   swift test
   ./build.sh install
   ```

3. Keep the change small and focused, one topic per PR.
4. Add a test for new behaviour in the core (`Sources/ClipKit`). Every test has a doc comment: the first line says what is guaranteed, the next lines say what the test does.
5. Describe the change in the PR and add a screenshot or GIF for UI changes.

## Code layout

- `Sources/ClipKit` is the core: models, rules, the clipboard service and adapters (ports and adapters, GRDB for storage).
- `Sources/ClipShelf` is the app: the SwiftUI shelf and the AppKit panel.

By contributing, you agree that your work is released under the [MIT License](LICENSE).
