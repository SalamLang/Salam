# Resizing an image in a Web Worker

`job.salam` runs in a worker: it makes a 4000x3000 picture, scales it down with `image.ResizeBilinearFilter` and sends the small copy back as a data URL. `page.salam` is the page: its tick counter keeps counting while the worker is busy.

```sh
salam build page.salam --platform=web --output=site
salam build job.salam --platform=js --output=site/job.js
cd site && python3 -m http.server 8000
```

Open `http://localhost:8000`. The page and the worker share no memory, so they only send each other text. WebAssembly builds are not covered by this example. `image.ResizeArea` does not run in JavaScript builds, so the example does not use it.
