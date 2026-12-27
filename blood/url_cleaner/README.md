# Clean URL in Blood

A [Blood](https://github.com/anomalyco/blood) port of `Sources/Vorssaint/Core/URLCleaning.swift`,
built to compare the size of the same utility in Swift and Blood. The app build does not use it.

`cleaning.blood` holds the ported logic. `main.blood` and `compare/main.swift` are matching
command-line front ends that exercise every part of it. The macOS pasteboard check
(`canRewritePasteboard`) is left out of both sides.

## Running

With Blood 0.0.25 and `swiftc` on `PATH`:

```sh
(cd blood/url_cleaner && blood test)
blood/url_cleaner/compare/compare.sh
build/url-cleaner/blood clean 'https://example.com/?utm_source=x&id=1'
```

`compare.sh` builds both versions into `build/url-cleaner`, checks that they print the same
output, and reports their sizes.

## Sizes

Measured on Linux x86-64 with Swift 6.0.3 and Blood 0.0.25:

| | Swift | Blood |
| --- | ---: | ---: |
| Binary (`swiftc -O`, default `blood build`) | 149,328 | 293,888 |
| Same, stripped | 106,280 | 293,880 |
| Size-optimized, stripped (`-Osize`, `--opt z`) | 98,112 | 193,368 |
| Hello world, stripped | 20,432 | 106,560 |
| Hello world, size-optimized and stripped | 16,344 | 55,624 |
| Logic source (bytes) | 14,920 | 16,323 |
| Logic source (lines) | 328 | 507 |

The Swift binary loads the Swift runtime and Foundation as shared libraries, which macOS ships
with the system. The Blood binary carries its runtime and the standard library code it uses.
Linking the Swift standard library statically on Linux produces a 55 MB binary.

## Differences

- Host parsing follows Foundation's `URLComponents` for ordinary links. Internationalized
  hosts are not normalized, and some malformed hosts may be accepted or rejected differently.
- Lowercasing uses Blood's one-to-one mapping, so a few characters such as `İ` lowercase
  differently than in Swift.
- Names are compared by bytes. Swift's `String` treats canonically equivalent Unicode
  spellings as equal.
