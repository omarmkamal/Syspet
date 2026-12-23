FROM nginxinc/nginx-unprivileged:alpine

RUN printf 'server {\n  listen 8080;\n  server_name localhost;\n  root /usr/share/nginx/html;\n  index index.html;\n  location / { try_files $uri $uri/ =404; }\n  location /data/ { alias /usr/share/nginx/html/data/; add_header Cache-Control "no-store, no-cache, must-revalidate"; expires off; }\n}\n' > /etc/nginx/conf.d/default.conf

COPY --chown=101:101 index.html /usr/share/nginx/html/index.html
COPY --chown=101:101 report.html /usr/share/nginx/html/report.html
COPY --chown=101:101 style.css /usr/share/nginx/html/style.css

EXPOSE 8080
