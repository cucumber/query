# Contributing

For general guidance on contributing to Cucumber, see https://github.com/cucumber/.github/blob/main/CONTRIBUTING.md

## Adding or changing query methods

This is a polyglot repo with several languages adhering to a common suite of
acceptance tests. A change should be made consistently across all languages.
Currently, the list is:

- Java (reference)
- JavaScript
- C# (.NET)
- Ruby
- c++
- Dart

Java is the reference implementation in the sense that it is responsible for
generating the fixtures that are used in the acceptance tests to verify all
implementations.

So your playbook for adding a method would be something like:

1. Add the method in `java/**/query/Query.java` with test(s) in `java/**/query/QueryTest.java`
2. Extend `java/**/query/QueryAcceptanceTest.java` to include verifications for the new
   method
3. Regenerate the testdata (See instructions below)
4. Implement other languages as required, using the acceptance tests to verify correctness

## Regenerate test data

The Java implementation can also regenerate all the samples. Use:

```shell
cd java
UPDATE_SAMPLES=true mvn test
```

## Types

Choosing which type to use in another language based on what we did in Java is
an inexact science. This table defines all the decisions we've made so far:

| Java          | JavaScript           | C#                 | Ruby         | Cpp                     | Dart        |
| ------------- | -------------------- | ------------------ | ------------ | ----------------------- | ----------- |
| `Optional<T>` | `T \| undefined`[^1] | `T?`               | `T \| nil`   | std::optional<T>        | `T?`        |
| `List<T>`     | `ReadonlyArray<T>`   | `List<T>`          | `Array<T>`   | std::vector<T>          | `List<T>`   |
| `Map<K, V>`   | `Map<K, V>`          | `Dictionary<K, V>` | `Hash<K, V>` | std::unordered_map<K,V> | `Map<K, V>` |
| `Map<K, V>`   | `Record<K, V>`       | `Dictionary<K, V>` | `Hash<K, V>` | std::unordered_map<K,V> | `Map<K, V>` |

[^1]: See <https://github.com/sindresorhus/meta/discussions/7>
