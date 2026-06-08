FROM debian:bookworm

RUN apt update && apt install -y nginx openssl \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /etc/nginx/ssl /var/www/html

ARG DOMAIN_NAME=rjacquet.42.fr
RUN openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/nginx/ssl/rjacquet.key \
    -out /etc/nginx/ssl/rjacquet.crt \
    -subj "/C=FR/ST=IDF/L=Paris/O=42/OU=rjacquet/CN=${DOMAIN_NAME}"

COPY conf/nginx.conf /etc/nginx/nginx.conf

EXPOSE 443

CMD ["nginx", "-g", "daemon off;"]
