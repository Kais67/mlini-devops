# Étape 1 : préparation
FROM node:20-alpine AS build
WORKDIR /app
COPY app.js .

# Étape 2 : image finale, légère
FROM node:20-alpine
WORKDIR /app
COPY --from=build /app/app.js .
EXPOSE 3500
CMD ["node", "app.js"]