# Contributing to Cucumber Query for Dart

See the [repository guide](../CONTRIBUTING.md) for adding queries and
regenerating the shared fixtures in `testdata/src`.

Run from `dart/` with Dart 3.9 or later:

```sh
dart pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
dart pub publish --dry-run
```
