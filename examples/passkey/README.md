# Passkey sign-up and sign-in

A Salam backend that makes and checks passkeys with `net.webauthn`, a web page
that uses `web.passkey`, and a phone app that signs in through the same page.

- [server.salam](server.salam): the backend. Accounts are kept in memory.
- [web.salam](web.salam): the page with "Sign up" and "Sign in".
- [phone/main.salam](phone/main.salam): the Android and iOS app.

## In a browser

```sh
cd examples/passkey
salam build --platform=web --inline web.salam --output=web.html
salam run server.salam
```

Then open `http://localhost:8080`. The server listens on `127.0.0.1` only.

## On a phone

A passkey belongs to a site, so the phone app opens the page of the server
in the system browser and gets a one-time code back. That needs the server
behind an `https` address of your own:

1. Run the server with `ORIGIN=https://your.domain` and `RP_ID=your.domain`
   behind a proxy that serves TLS and forwards to port 8080.
2. Set `SERVER` in `phone/main.salam` to the same address.
3. `salam run --platform=android main.salam -o out` in the `phone` folder, or
   `salam build --platform=ios main.salam -o out`.

The app sends the hash of a random text to the page, and the server gives the
account name only to the app that can show that text.

The phone app has not been tried on a phone.
