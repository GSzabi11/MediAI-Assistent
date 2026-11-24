# Frontend: Vite-build → nginx (:80), a /api-t a backend konténerre továbbítja (mint a Vite dev-proxy).
FROM node:24-alpine AS build
WORKDIR /src
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
# A Vite a repó gyökeréből olvasná a .env-et (envDir: '..'); a képben csak ez az egy, nem titkos érték kell
ENV VITE_API_BASE=/api
RUN npm run build

FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /src/dist /usr/share/nginx/html
EXPOSE 80
