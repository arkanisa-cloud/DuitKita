FROM node:22-alpine
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev
COPY src ./src
RUN mkdir -p /app/auth && chown node:node /app/auth
USER node
ENV AUTH_DIR=/app/auth
CMD ["node", "src/index.js"]
