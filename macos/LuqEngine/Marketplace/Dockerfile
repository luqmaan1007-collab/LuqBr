FROM node:22-alpine
RUN apk add --no-cache unzip
WORKDIR /app
COPY server.mjs ./server.mjs
ENV PORT=8787
EXPOSE 8787
CMD ["node","server.mjs"]
