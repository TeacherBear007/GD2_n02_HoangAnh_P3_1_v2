# frontend/Dockerfile

# -- Giai đoạn 1: Build React (Vite) --
FROM node:20-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .

# URL API được "nướng" vào bundle lúc build (Vite)
ARG VITE_API_URL
ENV VITE_API_URL=$VITE_API_URL
RUN npm run build

# -- Giai đoạn 2: Nginx (file tĩnh + reverse proxy sang backend) --
FROM nginx:1.27-alpine
COPY --from=build /app/dist /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
