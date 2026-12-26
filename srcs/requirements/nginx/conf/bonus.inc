resolver 127.0.0.11 valid=10s;
proxy_set_header Host $host;
proxy_set_header X-Forwarded-Proto https;

location = /portfolio {
    set $site static:80;
    proxy_pass http://$site/;
}
location = /status {
    set $monitor monitor:8080;
    proxy_pass http://$monitor/;
}
location = /adminer { return 301 /adminer/; }
location ^~ /adminer/ {
    set $adminer adminer:8080;
    proxy_pass http://$adminer;
    proxy_cookie_flags ~ secure httponly;
}
