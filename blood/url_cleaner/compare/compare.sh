#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Vorssaint

# Builds the Swift and Blood versions of the URL cleaner, checks that they
# print the same output, and reports their sizes.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
pkg="$(dirname "$here")"
root="$(cd "$pkg/../.." && pwd)"
out="$root/build/url-cleaner"
mkdir -p "$out"

# Keep the original logic and drop only the macOS pasteboard check.
sed -e '/^import UniformTypeIdentifiers$/d' -e '/MARK: - Automatic rewrite/,$d' \
    "$root/Sources/Vorssaint/Core/URLCleaning.swift" > "$out/URLCleaning.swift"
echo "}" >> "$out/URLCleaning.swift"

swiftc -O "$out/URLCleaning.swift" "$here/main.swift" -o "$out/swift"
(cd "$pkg" && blood build -o "$out/blood")
cp "$out/swift" "$out/swift.stripped"
cp "$out/blood" "$out/blood.stripped"
strip "$out/swift.stripped" "$out/blood.stripped"
swiftc -Osize "$out/URLCleaning.swift" "$here/main.swift" -o "$out/swift.small"
(cd "$pkg" && blood build --opt z -o "$out/blood.small")
strip "$out/swift.small" "$out/blood.small"

# Hello-world baselines for the runtime each language carries.
hello="$out/hello"
mkdir -p "$hello/src"
echo 'print("hello, world")' > "$hello/main.swift"
cat > "$hello/src/package.blood" <<'PACKAGE'
Package {
    name: "hello"
    version: "0.1.0"
    entry: "hello.main"
    toolchain: "0.0.25"
}
PACKAGE
cat > "$hello/src/main.blood" <<'MAIN'
namespace hello

pub fn main() needs { std.sys.Stdio } fails { std.sys.IoError } {
    std.sys.Stdio.write_out("hello, world\n")?
}
MAIN
swiftc -O "$hello/main.swift" -o "$hello/swift"
swiftc -Osize "$hello/main.swift" -o "$hello/swift.small"
(cd "$hello/src" && blood build -o "$hello/blood" && blood build --opt z -o "$hello/blood.small")
strip "$hello/swift" "$hello/swift.small" "$hello/blood" "$hello/blood.small"

cases=0
failures=0
check() {
    cases=$((cases + 1))
    local s b
    s="$("$out/swift" "$@" 2>&1; echo "exit=$?")" || true
    b="$("$out/blood" "$@" 2>&1; echo "exit=$?")" || true
    if [ "$s" != "$b" ]; then
        failures=$((failures + 1))
        printf 'MISMATCH %q\n--- swift\n%s\n--- blood\n%s\n' "$*" "$s" "$b" >&2
    fi
}

while IFS= read -r url; do
    check clean "$url"
    check clean "$url" "id, REF" "example.com|keep,youtube.com|v" "|utm_*,youtube.com|si"
done <<'URLS'
https://example.com/path?utm_source=news&id=42&fbclid=abc
 https://example.com/?GCLID=one&utm_campaign=x#section 
https://example.com/?id=42
https://example.com/?REF=one&id=42&source=two
https://youtu.be/abc?si=x&t=42
https://www.youtube.com/watch?v=1&si=x&feature=share
https://x.com/user/status/1?s=20&t=abc
https://open.spotify.com/track/abc?si=xyz
https://www.reddit.com/r/swift/?%24deep_link=true&%243p=x&share_id=y&sort=new
https://www.bilibili.com/video/BV1/?p=3&vd_source=abc
https://www.xiaohongshu.com/?shareRedId=a&exSource=b&id=1
https://www.tiktok.com/@a/video/1?_r=1&_t=2
https://www.instagram.com/p/1?igsh=abc
https://example.com/?redirect=https%3A%2F%2Fexample.org%2F%3Futm_source%3Dkeepme&gclid=1
https://example.com/?flag&utm_medium&utm_source=news&id=1
https://example.com/?%75tm_source=news&id=1
https://example.com/?utm_%ff=1&a%zz=2&keep=3
https://example.com/?utm_source=a&fbclid=b&utm_source=c
https://example.com/p?utm_source=x&
https://example.com/p?&utm_source=x&&id=%26
https://example.com/p#fragment?utm_source=x
https://example.com/p?x=%2f&q=é&utm_source=x
https://éxample.com/p?utm_source=x
https://user:pw@Example.com:8443/p?keep=1&id=1
https://[::1]:8443/p?id=1
https://[::1/p?id=1
https://example.com:abc/?id=1
https://exa|mple.com/?id=1
https://ex%61mple.com/?keep=1
http:///x?utm_source=1
https:example.com?utm_source=1
HTTPS://EXAMPLE.COM/?UTM_SOURCE=1
ftp://example.com/?utm_source=1
not a url
URLS

# Foundation's handling of a leading byte order mark varies by version.
# The port follows macOS 26 for hosts and parameter names, and Swift 6.0 and
# 6.1 on Linux. Swift 6.4's Foundation can keep the mark in parameter names.
swift_version="$(swiftc --version 2>/dev/null | sed -n 's/.*Swift version \([0-9]*\.[0-9]*\).*/\1/p' | head -1)"
if [ "$(uname -s)" = Darwin ]; then
    macos="$(sw_vers -productVersion | cut -d. -f1)"
    if [ "$macos" -le 26 ]; then
        check clean 'https://example.com/?%EF%BB%BFutm_source=1&id=1'
    fi
    if [ "$macos" -ge 26 ]; then
        check clean 'https://%EF%BB%BFexample.com/?ref=1' "" "example.com|ref"
    fi
else
    check clean 'https://example.com/?%EF%BB%BFutm_source=1&id=1'
    case "$swift_version" in
        6.0|6.1) check clean 'https://%EF%BB%BFexample.com/?ref=1' "" "example.com|ref" ;;
    esac
fi

check groups
check groups ref "weibo.com|sudaref,youtube.com|v" "|fbclid,youtube.com|si"
check store " Ref, source,ref " "youtube.com|si, |ref,bad,x.com|"
check store "" ""
for site in " https://WWW.Weibo.com/path?x=1 " "https://user:pass@[2001:db8::1]:8080/x" \
    "shop.example.com:8080" "not a host" ".example.com" "https://user@:8080/x" "example.com|ref" "www."; do
    check site "$site"
done
for name in " Ref " "a=b" "" "a b" "x,y"; do
    check name "$name"
done
check
check bogus

size() { wc -c < "$1" | tr -d ' '; }
printf '%-22s %12s %12s\n' "" "Swift" "Blood"
printf '%-22s %12s %12s\n' "binary (bytes)" "$(size "$out/swift")" "$(size "$out/blood")"
printf '%-22s %12s %12s\n' "stripped (bytes)" "$(size "$out/swift.stripped")" "$(size "$out/blood.stripped")"
printf '%-22s %12s %12s\n' "size-optimized (bytes)" "$(size "$out/swift.small")" "$(size "$out/blood.small")"
printf '%-22s %12s %12s\n' "hello world (bytes)" "$(size "$hello/swift")" "$(size "$hello/blood")"
printf '%-22s %12s %12s\n' "hello small (bytes)" "$(size "$hello/swift.small")" "$(size "$hello/blood.small")"
printf '%-22s %12s %12s\n' "logic source (bytes)" "$(size "$out/URLCleaning.swift")" "$(size "$pkg/cleaning.blood")"
printf '%-22s %12s %12s\n' "logic source (lines)" "$(wc -l < "$out/URLCleaning.swift" | tr -d ' ')" "$(wc -l < "$pkg/cleaning.blood" | tr -d ' ')"
if [ "$(uname -s)" = Darwin ]; then
    otool -L "$out/swift.stripped" "$out/blood.stripped" "$hello/swift" "$hello/blood"
fi
printf '%d of %d cases matched\n' "$((cases - failures))" "$cases"
[ "$failures" -eq 0 ]
