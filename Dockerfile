# Serves a web build made on this machine; scripts/deploy.sh runs both steps.
FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY build/web /usr/share/nginx/html
