FROM nginx:stable-alpine

# Herramientas necesarias para generar el certificado SSL y el fichero de contraseñas
RUN apk add --no-cache openssl apache2-utils

# Certificado SSL autofirmado (válido 365 días).
# En producción se usaría un certificado firmado por una CA, pero para este
# caso práctico un certificado autofirmado es suficiente.
RUN mkdir -p /etc/nginx/certs && \
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
      -keyout /etc/nginx/certs/server.key \
      -out    /etc/nginx/certs/server.crt \
      -subj   "/C=ES/ST=Madrid/L=Madrid/O=UNIR/OU=DevOps/CN=casopractico2"

# Fichero de contraseñas para la autenticación básica HTTP.
# Usuario: alumno  |  Contraseña: unir2026
RUN htpasswd -cb /etc/nginx/.htpasswd alumno unir2026

# Configuración de nginx: HTTPS en puerto 443 con auth básica
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Página web
COPY index.html /usr/share/nginx/html/index.html

EXPOSE 443

CMD ["nginx", "-g", "daemon off;"]
