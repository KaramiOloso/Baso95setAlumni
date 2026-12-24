/* 95 Alumni app — service worker: keeps the site shell available offline.
   Pages always come from the network first, so members see the newest version;
   static files come from the cache first for speed, and update in the background. */
const CACHE_NAME = "baso95-v32";
const CORE = [
  "./",
  "./index.html",
  "./styles.css",
  "./logo.svg",
  "./manifest.webmanifest",
  "./icon.svg",
  "./icon-192.png",
  "./icon-512.png",
  "./icon-512-maskable.png",
  "./apple-touch-icon.png",
  "./pay.html",
  "./dues.html",
  "./album.html",
  "./album/photo-01.jpg",
  "./album/photo-02.jpg",
  "./album/photo-03.jpg",
  "./album/photo-04.jpg",
  "./album/photo-05.jpg",
  "./album/photo-06.jpg",
  "./album/photo-07.jpg",
  "./album/photo-08.jpg",
  "./album/photo-09.jpg",
  "./album/photo-10.jpg",
  "./album/photo-11.jpg",
  "./album/photo-12.jpg",
  "./album/photo-13.jpg",
  "./album/photo-14.jpg"
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(CORE)).then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    ).then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (event) => {
  if (event.request.method !== "GET") return;
  var isPage = event.request.mode === "navigate" ||
    (event.request.destination === "document") ||
    (event.request.headers.get("accept") || "").indexOf("text/html") !== -1;
  if (isPage) {
    // Pages: network first, so a new version reaches members straight away;
    // fall back to the saved copy when there is no connection.
    event.respondWith(
      fetch(event.request).then((response) => {
        if (response.ok) {
          var copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy));
        }
        return response;
      }).catch(() => caches.match(event.request))
    );
    return;
  }
  // Everything else (styles, images, icons): saved copy first, refreshed in the background.
  event.respondWith(
    caches.match(event.request).then((cached) => {
      var network = fetch(event.request).then((response) => {
        if (response.ok && event.request.url.startsWith(self.location.origin)) {
          var copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy));
        }
        return response;
      }).catch(() => cached);
      return cached || network;
    })
  );
});
