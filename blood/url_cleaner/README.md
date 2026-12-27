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
output, and reports their sizes alongside stripped hello-world binaries. On macOS it also
lists the libraries each binary links.

## Sizes

### macOS

Measured on macOS 26.6.2 (arm64, Apple Silicon) with Apple Swift 6.4.2 and Blood 0.0.25.
All 89 comparison cases matched. These figures predate a later change that extends the
byte order mark handling for parameter names to Linux; macOS behavior is unchanged.

| | Swift | Blood |
| --- | ---: | ---: |
| Binary (`swiftc -O`, default `blood build`) | 158,856 | 335,410 |
| Same, stripped | 130,496 | 335,440 |
| Size-optimized, stripped (`-Osize`, `--opt z`) | 131,080 | 235,400 |
| Hello world, stripped | 50,376 | 152,904 |
| Hello world, size-optimized and stripped | 50,376 | 102,344 |
| Logic source (bytes) | 14,920 | 16,783 |
| Logic source (lines) | 328 | 519 |

The hello-world programs print `hello, world` with Swift's `print` and Blood's
`std.sys.Stdio.write_out`. Blood's default build already omits most symbols, so `strip`
only rewrites the ad-hoc code signature and the file grows by a few bytes.

Libraries reported by `otool -L`:

| Binary | Linked libraries |
| --- | --- |
| Swift URL cleaner | `libSystem.B.dylib`, `Foundation`, `libobjc.A.dylib`, `libswiftCore.dylib`, and weak links to `libswiftCoreFoundation`, `libswiftDispatch`, `libswiftIOKit`, `libswiftObjectiveC`, `libswiftXPC` and `libswift_Builtin_float` |
| Blood URL cleaner | `libSystem.B.dylib` |
| Swift hello world | `libSystem.B.dylib`, `libswiftCore.dylib` |
| Blood hello world | `libSystem.B.dylib` |

### Linux

Measured on Linux x86-64 with Swift 6.0.3 and Blood 0.0.25. All 89 comparison cases matched.

| | Swift | Blood |
| --- | ---: | ---: |
| Binary (`swiftc -O`, default `blood build`) | 149,328 | 294,848 |
| Same, stripped | 106,280 | 294,840 |
| Size-optimized, stripped (`-Osize`, `--opt z`) | 98,112 | 193,960 |
| Hello world, stripped | 12,056 | 106,464 |
| Hello world, size-optimized and stripped | 12,056 | 55,560 |
| Logic source (bytes) | 14,920 | 16,773 |
| Logic source (lines) | 328 | 517 |

The Swift binary loads the Swift runtime and Foundation as shared libraries, which macOS ships
with the system. The Blood binary carries its runtime and the standard library code it uses.
Linking the Swift standard library statically on Linux produces a 55 MB binary.

## Differences

- Host parsing follows Foundation's `URLComponents` for ordinary links. Internationalized
  hosts are not normalized, and some malformed hosts may be accepted or rejected differently.
  On both platforms, Foundation applies IDNA to hosts without percent escapes, decodes
  `xn--` labels, rejects hosts longer than 2,048 bytes, and handles zone IDs in bracketed
  IP literals its own way.
- Foundation's treatment of a leading byte order mark (U+FEFF) in percent-decoded text
  depends on its version. The port follows macOS 26 and Swift 6.0 on Linux:
  - Parameter names lose one leading mark on every platform, as `removingPercentEncoding`
    does on macOS 15 and 26 and on Linux. The Swift implementation added in Swift 6.4 for
    Apple platforms keeps the mark when it is enabled, so macOS 27 may differ.
  - Hosts lose one leading mark on macOS and keep it on Linux. `URLComponents.host` started
    dropping it with Swift 6.2, which ships in macOS 26. macOS 15 keeps it, and
    Swift 6.2 and later on Linux drop it, so the port differs from Foundation there.

  `compare.sh` skips these cases on the versions where the port may differ.
- Lowercasing uses Blood's one-to-one mapping, so a few characters such as `İ` lowercase
  differently than in Swift.
- Names are compared by bytes. Swift's `String` treats canonically equivalent Unicode
  spellings as equal.
