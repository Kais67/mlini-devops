ARG NODE_VERSION=20

# Étape 1 : préparation
FROM node:${NODE_VERSION}-alpine AS build
WORKDIR /app
COPY app.js .

# Étape 2 : image finale, légère
FROM node:${NODE_VERSION}-alpine
WORKDIR /app
COPY --from=build /app/app.js .
EXPOSE 3500
CMD ["node", "app.js"]