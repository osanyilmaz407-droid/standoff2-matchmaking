# ═══════════════════════════════════════════════════════════
# Standoff 2 Matchmaking — Multi-stage Dockerfile
#
# Stage 1 (builder) : Frontend bağımlılıklarını kurar ve
#                     Vite production build'ini çalıştırır.
#                     Çıktı: /app/frontend/dist
#
# Stage 2 (runner)  : Yalnızca backend bağımlılıkları +
#                     Stage 1'den kopyalanan dist klasörü.
#                     Geliştirme araçları (nodemon, vite…)
#                     final image'a dahil edilmez.
#
# Build: docker build -t standoff2-mm .
# Run  : docker run -p 3000:3000 --env-file backend/.env standoff2-mm
# ═══════════════════════════════════════════════════════════

# ── Stage 1: Frontend build ───────────────────────────────
FROM node:20-alpine AS builder

WORKDIR /app

# Önce yalnızca package dosyalarını kopyala.
# Bağımlılıklar değişmedikçe bu katman cache'den gelir;
# kaynak kodu değişimlerinde yalnızca sonraki adımlar yeniden çalışır.
COPY frontend/package.json frontend/package-lock.json* ./frontend/
RUN npm ci --prefix frontend --omit=dev=false

# Kaynak kodu kopyala ve build al
COPY frontend/ ./frontend/
RUN npm run build --prefix frontend
# Çıktı: /app/frontend/dist


# ── Stage 2: Production runner ────────────────────────────
FROM node:20-alpine AS runner

# Güvenlik: root yerine özel kullanıcıyla çalış
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

WORKDIR /app

# Yalnızca production backend bağımlılıkları
COPY backend/package.json backend/package-lock.json* ./backend/
RUN npm ci --prefix backend --omit=dev

# Backend kaynak kodunu kopyala
COPY backend/src ./backend/src

# Stage 1'deki frontend dist'i backend'in beklediği yola kopyala
# (app.js: path.join(__dirname, '..', '..', 'frontend', 'dist'))
COPY --from=builder /app/frontend/dist ./frontend/dist

# Kullanıcıyı değiştir
USER appuser

# Socket.io + Express portu
EXPOSE 3000

# Üretim ortamını işaretle
ENV NODE_ENV=production

# Başlatma komutu
CMD ["node", "backend/src/server.js"]
