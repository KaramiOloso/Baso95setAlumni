/* 95 Alumni app — service worker: keeps the site shell available offline.
   Pages always come from the network first, so members see the newest version;
   static files come from the cache first for speed, and update in the background. */
const CACHE_NAME = "baso95-v33";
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
  "./album/photo-14.jpg",
  "./album/photo-15.jpg",
  "./album/photo-16.jpg",
  "./album/photo-17.jpg",
  "./album/photo-18.jpg",
  "./album/photo-19.jpg",
  "./album/photo-20.jpg",
  "./album/photo-21.jpg",
  "./album/photo-22.jpg",
  "./album/photo-23.jpg",
  "./album/photo-24.jpg",
  "./album/photo-25.jpg",
  "./album/photo-26.jpg",
  "./album/photo-27.jpg",
  "./album/photo-28.jpg",
  "./album/photo-29.jpg",
  "./album/photo-30.jpg",
  "./album/photo-31.jpg",
  "./album/photo-32.jpg",
  "./album/photo-33.jpg",
  "./album/photo-34.jpg",
  "./album/photo-35.jpg",
  "./album/photo-36.jpg",
  "./album/photo-37.jpg",
  "./album/photo-38.jpg",
  "./album/photo-39.jpg",
  "./album/photo-40.jpg",
  "./album/photo-41.jpg",
  "./album/photo-42.jpg",
  "./album/photo-43.jpg",
  "./album/photo-44.jpg",
  "./album/photo-45.jpg",
  "./album/photo-46.jpg",
  "./album/photo-47.jpg",
  "./album/photo-48.jpg",
  "./album/photo-49.jpg",
  "./album/photo-50.jpg",
  "./album/photo-51.jpg",
  "./album/photo-52.jpg",
  "./album/photo-53.jpg",
  "./album/photo-54.jpg",
  "./album/photo-55.jpg",
  "./album/photo-56.jpg",
  "./album/photo-57.jpg",
  "./album/photo-58.jpg",
  "./album/photo-59.jpg",
  "./album/photo-60.jpg",
  "./album/photo-61.jpg",
  "./album/photo-62.jpg",
  "./album/photo-63.jpg",
  "./album/photo-64.jpg",
  "./album/photo-65.jpg",
  "./album/photo-66.jpg",
  "./album/photo-67.jpg",
  "./album/photo-68.jpg",
  "./album/photo-69.jpg",
  "./album/photo-70.jpg",
  "./album/photo-71.jpg",
  "./album/photo-72.jpg",
  "./album/photo-73.jpg",
  "./album/photo-74.jpg",
  "./album/photo-75.jpg",
  "./album/photo-76.jpg",
  "./album/photo-77.jpg",
  "./album/photo-78.jpg",
  "./album/photo-79.jpg",
  "./album/photo-80.jpg",
  "./album/photo-81.jpg",
  "./album/photo-82.jpg",
  "./album/photo-83.jpg",
  "./album/photo-84.jpg",
  "./album/photo-85.jpg",
  "./album/photo-86.jpg",
  "./album/photo-87.jpg",
  "./album/photo-88.jpg",
  "./album/photo-89.jpg",
  "./album/photo-90.jpg",
  "./album/photo-91.jpg",
  "./album/photo-92.jpg",
  "./album/photo-93.jpg",
  "./album/photo-94.jpg",
  "./album/photo-95.jpg",
  "./album/photo-96.jpg",
  "./album/photo-97.jpg",
  "./album/photo-98.jpg",
  "./album/photo-99.jpg",
  "./album/photo-100.jpg",
  "./album/photo-101.jpg",
  "./album/photo-102.jpg",
  "./album/photo-103.jpg"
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
