# Security review plan for cryptography, TLS, VPN and SSH code

Status: plan. No part of this has been done yet. Until it has, every package
named in the scope below is **experimental** (see
[../STD_TIERS.md](../STD_TIERS.md)): it was written to interoperate with real
implementations and is tested against them, but it has not had an independent
cryptographic review, and nobody should rely on it to protect something that
matters more than the cost of a mistake. Nothing in this document says a
package was reviewed.

The one earlier piece of review work, a single reviewer reading and fuzzing the
VPN and proxy stack, is recorded in
[../VPN_SECURITY_REVIEW.md](../VPN_SECURITY_REVIEW.md). That page says what it
is not: it is not an audit, and it lists parts that were not read in depth
(the utls ClientHello builder, Reality certificate construction, TLS record
reassembly and the newer crypto files, among others). This plan covers those
gaps and the rest of the cryptographic code.

## Scope

| Area             | Code                                                                                                                                                                                                                                                                                         |
| ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Primitives       | `std/crypto` (hashes, HMAC, PBKDF2, bcrypt, random), `std/tls` ciphers and curves (`aes*`, `gcm`, `chacha`, `ec`, `p256*`, `p384`, `x25519`, `ed25519`, `ecdsa*`, `rsa*`, `bigint`, `mlkem`, `keccak`, `hkdf`) and `std/ssh` equivalents (`aes`, `bigint`, `x25519`, `kdf`, `mac`, `rsakey`) |
| Protocols        | `std/tls` (handshakes, record layer, X.509 and chain verification: `x509*`, `certchain`, `verify`, `handshake13`, `tls12`, `record`), `std/ssl`, `std/ssh`, `std/sshd`, `std/sftpd`, `std/jwt`, `std/webpush`                                                                                |
| Proxy and VPN    | `std/net/{tunnel,socks,httpproxy,shadowsocks,vless,vmess,trojan,transport,reality,utls,doh,censor,vpn,tun,udprelay}`                                                                                                                                                                         |
| Secrets handling | `std/os/secret`, key and buffer wiping, `crypto.SecretEquals`, the random source (`std/crypto/random.salam`)                                                                                                                                                                                 |
| Compiler side    | How the backends compile this code: a constant time source can be turned into a branch by an optimizer                                                                                                                                                                                       |

Out of scope for this plan: protocol weaknesses defined by the specification
itself (VMess, legacy Shadowsocks), and traffic analysis.

## What to check

### Constant time

For each secret-dependent operation, decide whether the work done depends on
the secret value, and if it does, whether that is acceptable and documented.

1. Comparisons of MACs, tags, passwords, tokens, signatures and padding:
   no early exit. Look for `==` on `str` or buffers and for loops that return
   at the first difference. `crypto.SecretEquals` and `transport.Equal` are the
   reference points; every other comparison on secret data should use one of
   them or a copy of the same shape. `std/jwt/jwt_verify.salam` and
   `std/ssh/packet.salam` are the first places to read.
2. Table lookups indexed by secret data (AES S-boxes, Galois field tables).
   `std/tls/aes.salam` is a bit-sliced software AES and
   [../HARDWARE_CRYPTO.md](../HARDWARE_CRYPTO.md) describes the AES-NI and
   Crypto Extensions path; confirm neither addresses memory by a secret, and
   check any other AES code (`std/ssh/aes.salam`) the same way.
3. Branches on secret data: scalar multiplication on `p256`, `p384`, `ec`,
   `x25519`, `ed25519`, the ladder or window code in `p256fast`, modular
   exponentiation in `bigint` (`std/tls/bigint.salam` and
   `std/ssh/bigint.salam`), RSA private operations in `rsa_fast` and
   `rsa_sign`, and ML-KEM (`mlkem`) decapsulation and its re-encryption
   comparison.
4. Variable-time arithmetic on secrets: big number division, modular
   reduction and inversion, comparison and trimming of leading zeros. Check
   for countermeasures that already exist (RSA and Diffie-Hellman blinding in
   `rsa_fast` and `std/ssh/bigint.salam`) and whether they cover every secret
   exponent.
5. Error behaviour that leaks through a different path or message: padding
   checks in CBC modes, RSA decryption failures, AEAD tag failures, and
   handshake failures that tell a prober which step failed.
6. Nonce, IV and counter handling: no reuse, no wrap (see the VMess counter
   note in the VPN review), and signature nonces (`ecdsa_sign`) derived
   deterministically or from a checked random source.
7. Wiping: keys, shared secrets and intermediate buffers are cleared before
   they are freed, on every exit path including errors.
8. The random source: every key, nonce and salt comes from the operating
   system generator, and failure to read it is an error and not a silent zero.

### Correctness against references

- Known-answer and edge-case test vectors from the standards and from Project
  Wycheproof for AES-GCM, ChaCha20-Poly1305, ECDSA, ECDH, X25519, Ed25519,
  RSA, HKDF and HMAC. The existing `selftest*` files in `std/tls` and `std/ssh`
  are the starting set; record which vectors are not yet there.
- Differential testing of every primitive against a trusted implementation
  (OpenSSL or BoringSSL) on random and on boundary inputs: zero, one, `n-1`,
  field-size edges, point at infinity, invalid points not on the curve,
  non-canonical encodings.
- Protocol interoperability, repeated for each release: the existing harnesses
  in `tools/interop` against xray, sing-box and shadowsocks-rust, plus
  matching checks for TLS and SSH against OpenSSL, OpenSSH and Go where they
  do not exist yet.
- X.509 and chain validation: hostname matching, name constraints, path
  length, key usage, expiry, algorithm downgrade, and behaviour with
  malformed DER (`asn1`, `x509`, `x509ext`).

### Memory safety and parser robustness

- Fuzz every parser that sees untrusted bytes: TLS records and handshake
  messages, ASN.1 and X.509, SSH packets and key files, SOCKS, Trojan, VLESS,
  VMess, Shadowsocks, HPACK, WebSocket frames, DNS, JWT. `tools/fuzz` already
  covers many proxy parsers; list those that are not covered (the VPN review
  names the gRPC frame reader, HTTP/2 frames and TLS record reassembly).
- Run the fuzzers and the self-tests under `--asan` and with the leak checks.
- Bounds, integer width and signedness of every length field read from the
  network, since `int` is 32 bits (finding 2 in the VPN review was this).

### The compiler's part

Source that looks constant time can stop being so after compilation. For each
backend that ships (native, LLVM and C), compile the primitives and inspect or
measure them (see below). Note that `--release` assumes signed arithmetic does
not overflow on LLVM and that `pure` functions can be merged; neither changes
secrets handling by itself, but both are checked where a primitive uses them.

## Tools

Nothing below has been run for this plan yet. This is what the review uses.

- `salam build --asan`, the self-tests in `std/tls` and `std/ssh`, and
  `tools/fuzz/salamfuzz.salam` and `tools/fuzz/proxy_parsers.salam`.
- `tools/interop` for the protocol checks above.
- Timing leak tests with a statistical tool such as dudect on the compiled
  primitives, and a dynamic check that marks secrets as uninitialized under
  Valgrind and watches for branches and addresses that depend on them
  (the ctgrind technique), run for the native and LLVM builds on x86-64.
- Disassembly of the hot secret paths of each backend, searching for
  data-dependent branches and loads.
- Wycheproof vectors, and OpenSSL, BoringSSL, OpenSSH and Go as oracles.

## Order of work

1. Primitives and the code they call in the TLS record layer: `crypto`, then
   `tls` AES, GCM, ChaCha, hashes, HKDF, then curves and signatures, then RSA
   and big numbers.
2. X.509 and TLS handshakes, then `ssl`.
3. SSH and `sshd` and `sftpd`, then JWT and web push.
4. The parts of the proxy and VPN stack that VPN_SECURITY_REVIEW.md lists as
   not reviewed in depth.
5. Re-run the checks that depend on the compiler for each release that
   changes a backend.

## What the result looks like

- A findings list per package in the same shape as the VPN review, with
  severity, the fix and the test.
- A line in each package's page and in [../STD_TIERS.md](../STD_TIERS.md) with
  the date, the commit that was reviewed, who reviewed it and what was in
  scope. A package moves out of experimental only when that line exists and
  the other rules in STD_TIERS.md also hold.
- Any fix of a vulnerability follows [../../SECURITY.md](../../SECURITY.md).
- Changes to a package after its review are re-reviewed when they touch the
  secret-dependent paths listed above.

Who reviews it is open. The plan is written so that an outside reviewer can
take it as a scope document.
