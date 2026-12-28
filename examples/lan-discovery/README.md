# Finding a server on the local network

`server.salam` runs an HTTP server and announces it over mDNS as `_salam-demo._tcp`. `find.salam` searches for that kind of service, then asks what it found for its page.

```sh
salam run server.salam
salam run find.salam
```

Run them on one computer or on two in the same network. A firewall must allow UDP port 5353. On phones this needs more than the program: iOS only lets apps with Apple's multicast entitlement use raw mDNS, and Android phones usually need a multicast lock, which the mobile host does not take yet.
