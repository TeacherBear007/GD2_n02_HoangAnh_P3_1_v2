# backend/Dockerfile
FROM node:20-alpine

WORKDIR /app
ENV NODE_ENV=production

# Cài thư viện trước để tận dụng cache layer
COPY package*.json ./
RUN npm ci --omit=dev

# Copy code (đã loại .env, node_modules bằng .dockerignore)
COPY --chown=node:node . .

# Thư mục upload cho user "node" ghi được (sẽ được mount named volume)
RUN mkdir -p /app/uploads && chown -R node:node /app/uploads
USER node

EXPOSE 5000
CMD ["node", "server.js"]
