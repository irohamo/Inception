# Developer setup

## Prepare a dedicated VM

Use a fresh Linux VM with the skawakam account, rootful Docker Engine, Docker Compose v2, Git, GNU Make, OpenSSL, curl and internet access for builds. Confirm `docker version` and `docker compose version` work as the project user.

Before creating any volumes, configure the VM's Docker daemon. The example uses the rootful daemon's data-root setting, which affects **every project on that daemon**. Changing it on a populated host can make existing images, containers and volumes inaccessible. Use a dedicated VM. If daemon.json already exists, merge the setting manually and preserve other keys.

From the cloned repository root, on a fresh VM with no daemon.json:

```sh
sudo install -d -m 0711 /home/skawakam/data
sudo install -d /etc/docker
sudo cp -n srcs/tools/daemon.json.example /etc/docker/daemon.json
sudo dockerd --validate --config-file=/etc/docker/daemon.json
sudo systemctl restart docker
docker info --format '{{.DockerRootDir}}'
```

Expect /home/skawakam/data/docker. In the browser machine's /etc/hosts, map skawakam.42.fr to the VM address. For a browser inside the VM, add this line:

```text
127.0.0.1 skawakam.42.fr
```

For a browser on another machine, use the reachable VM IP both in that hosts entry and in NGINX_BIND_IP in srcs/.env.

## Build and launch

Run `make setup` to copy srcs/.env.example if needed, generate missing random passwords and create the local certificate and key. Review srcs/.env before the first installation. Set real contact email addresses if needed. Use simple unquoted values for DOMAIN_NAME and NGINX_BIND_IP. Keep WP_OWNER free of the substring admin in any case. The two WordPress passwords seed new accounts. Database passwords are applied at startup. Keep secrets and .env out of Git.

```sh
make
make ps
make check
make check-storage
```

The first start may take a few seconds after Compose returns. The equivalent launch after setup is `docker compose -f srcs/docker-compose.yml up --build -d`. Use `make build` to rebuild images, `make logs` for recent logs, and `make re` to recreate containers. The site URL is set from DOMAIN_NAME on startup. Changing a live domain may also require migration of embedded links in posts.

## Data and maintenance

| Named volume | Container path | Host path on this VM |
| --- | --- | --- |
| inception_mariadb_data | /var/lib/mysql | /home/skawakam/data/docker/volumes/inception_mariadb_data/_data |
| inception_wordpress_data | /var/www/html | /home/skawakam/data/docker/volumes/inception_wordpress_data/_data |

```sh
docker volume ls
docker volume inspect inception_mariadb_data inception_wordpress_data
docker compose -f srcs/docker-compose.yml exec wordpress runuser -u www-data -- wp post list
docker compose -f srcs/docker-compose.yml exec mariadb mariadb -u root
```

To verify persistence, create a draft and upload an image, run `make down`, then `make` and check both in the dashboard. Avoid `down -v` because it removes named volumes. Back up both volumes with services stopped and save the associated secrets separately. A fresh VM creates a new site unless you restore data. The WordPress image seeds an empty site directory. Rebuilding it alone does not upgrade a populated site.

<a id="service-checks"></a>
## サービス構成と動作確認

### 1. 初回起動とヘルスチェック

[VMの準備](#prepare-a-dedicated-vm) でDockerの保存先を設定したら、リポジトリのルートで次を実行する。

```sh
git log -1 --oneline
docker info --format '{{.DockerRootDir}}'
make
make ps
make check
make check-storage
```

- `make` は [setup.sh](srcs/tools/setup.sh) で不足している設定・パスワード・証明書を生成し、Composeでイメージをビルドして起動する。初回はWordPressのインストール完了を待つ。
- `make ps` で3サービスが起動し、VM側に公開されるのはNGINXの443番だけ。起動途中でチェックに失敗したら `make logs` で各サービスのログを読む。
- `make check` でNGINXの設定、WordPressのユーザーと権限、HTTPSの応答を確認する。最後は `HTTPS 200`。ブラウザからの名前解決は[別途確認する](USER_DOC.md#site-checks)。
- `make check-storage` で両方の保存先が `/home/skawakam/data/` 配下にあることを確認する。

### 2. HTTPSリクエストの処理経路

| 区間 | 何が起きるか | 設定を見る場所 |
| --- | --- | --- |
| ブラウザ → NGINX | 443番でTLSを処理し、画像などの静的ファイルを共有ボリュームから読み取る。 | [NGINX設定](srcs/requirements/nginx/conf/default.conf) の `listen` と `root` |
| NGINX → WordPress | PHPの実行をFastCGIで `wordpress:9000` に依頼する。PHP-FPMが9000番で待ち受ける。 | [送信先](srcs/requirements/nginx/conf/default.conf) の `fastcgi_pass` と [受信側](srcs/requirements/wordpress/conf/zz-inception.conf) の `listen` |
| WordPress → MariaDB | Composeが渡す `MYSQL_HOST=mariadb` をWP-CLIが初期設定時に `DB_HOST` として保存する。DBの接続先は `mariadb:3306`。 | [Compose](srcs/docker-compose.yml) と [WordPress起動スクリプト](srcs/requirements/wordpress/tools/entrypoint.sh) の `--dbhost` |

以下のコマンドは同じターミナルで実行する。`dc` はこのシェルだけで使えるComposeの省略形。

```sh
dc() { docker compose -f srcs/docker-compose.yml "$@"; }
dc ps
docker network inspect inception_inception | grep '"Name"'
dc exec nginx getent hosts wordpress
dc exec wordpress printenv MYSQL_HOST
dc exec nginx grep ssl_protocols /etc/nginx/sites-enabled/default
```

- 3サービスが同じブリッジネットワークに参加し、DockerのDNSがサービス名を現在のIPに変換する。コンテナを作り直してIPが変わっても、同じ名前で接続できる。
- サイト設定の `ssl_protocols TLSv1.2 TLSv1.3;` と実際の通信を照合する。次のテストはVM内で実行する。各バージョンで `200`、HTTPの80番は接続失敗が期待値。古いTLSでクライアント側に `no protocols available` が出た場合、サーバーの拒否を実証したことにはならない。

```sh
domain=$(sed -n 's/^DOMAIN_NAME=//p' srcs/.env)
for v in 1.2 1.3; do
    curl --noproxy '*' --resolve "$domain:443:127.0.0.1" --cacert "secrets/$domain.crt" \
        --tlsv"$v" --tls-max "$v" -sS -o /dev/null -w "TLS $v → %{http_code}\n" "https://$domain/"
done
curl --noproxy '*' -I http://127.0.0.1/
```

### 3. コンテナの起動処理とPID 1

```sh
grep -E '^(FROM|ENTRYPOINT|CMD)' srcs/requirements/*/Dockerfile
for service in nginx wordpress mariadb; do
    dc exec -T "$service" cat /proc/1/comm
done
```

Dockerfileはイメージの作り方を定義する。Composeは起動するサービス、接続先、ボリューム、秘密情報を組み合わせる。各起動スクリプトは初期化後に `exec "$@"` でサービス本体に置き換わる。上の順に `nginx`、`php-fpm8.2`、`mariadbd` がPID 1になる。サービスが異常終了したときの再起動方針は `restart: unless-stopped`。

### 4. MariaDBに保存されたページとコメントの確認

[ブラウザでコメントを投稿し、固定ページを編集](USER_DOC.md#site-checks)してから、VM内でMariaDBコンテナのローカルソケットに接続する。

```sh
dc exec mariadb mariadb -u root wordpress
```

`MariaDB [wordpress]>` で次を実行する。テスト用の本文を変えた場合は検索語も合わせる。

```sql
SHOW TABLES;
SELECT post_title FROM wp_posts
WHERE post_type = 'page' AND post_content LIKE '%Hello 42%';
SELECT comment_author, comment_content FROM wp_comments
WHERE comment_content LIKE '%Review 42%';
EXIT;
```

`post_type = 'page'` で固定ページに絞り、編集履歴の `revision` を除く。WordPressは通常の処理に専用のDBユーザーを使う。ここでは管理者としてローカル接続して保存内容を確認している。

### 5. ボリュームの保存先と再起動後の確認

```sh
docker volume ls
docker volume inspect inception_mariadb_data inception_wordpress_data
```

`Mountpoint` を上の[保存先一覧](#data-and-maintenance)と照合する。投稿・コメントはMariaDB、アップロードした画像本体はWordPressのボリュームに残る。NGINXは同じWordPressボリュームを読み取り専用で使う。

VMを再起動し、ログイン後にリポジトリのルートへ戻って `make start` → `make ps` → `make check` の順に実行する。ブラウザで同じページ、コメント、画像を再確認する。永続化の確認中はボリュームを削除する `down -v` を使わない。

## Bonus implementation

The Makefile combines srcs/docker-compose.yml with srcs/bonus.yml. Each extra service has a Dockerfile in srcs/requirements/bonus. Bonus mode selects the cached WordPress build stage, installs the Redis plugin and generates separate FTP and Redis secrets. The Redis password must be lowercase hexadecimal. Redis holds disposable cache data in memory only. The standard stage disables the plugin on return to mandatory mode. Both modes reuse the same two named volumes.

NGINX proxies /portfolio, /status and /adminer/ over the Docker bridge. The monitor checks seven TCP ports on each request. FTP uses explicit TLS with loopback-only ports 2121 and 30000–30005 for passive transfers. Its user is restricted to wp-content/uploads on the shared WordPress volume. To inspect individual services, run:

```sh
docker compose -f srcs/docker-compose.yml -f srcs/bonus.yml ps
docker compose -f srcs/docker-compose.yml -f srcs/bonus.yml logs --tail 20 redis ftp
```

<a id="bonus-checks"></a>
### 追加サービスの構成と動作確認

`make bonus` は [基本構成](srcs/docker-compose.yml) に [追加構成](srcs/bonus.yml) を重ねる。WordPressはRedis用のビルド段階に切り替わり、NGINXは[追加ルート](srcs/requirements/nginx/conf/bonus.inc)を読み込む。起動後は `make bonus-check` と[ブラウザでの確認](USER_DOC.md#追加サービスの動作確認)を行う。

| サービス | 仕組みと確認箇所 |
| --- | --- |
| [Redis](srcs/requirements/bonus/redis/start.sh) | WordPressが繰り返し使うオブジェクトをメモリに保持し、DBへの問い合わせを減らす。`make bonus-check` はWP-CLIからRedisへの接続を確認する。 |
| [FTPS](srcs/requirements/bonus/ftp/server.py) | 制御とデータの両方でTLSを要求する。FTPユーザーのルートはWordPressと共有するボリュームの `wp-content/uploads`。VM内で転送後に下のコマンドで同じファイルを確認する。 |
| [静的サイト](srcs/requirements/bonus/static/index.html) | NGINXが `/portfolio` を `static:80` に転送する。HTMLとCSSだけで配信でき、PHPやDBの処理は不要。 |
| [Adminer](srcs/requirements/bonus/adminer/Dockerfile) | NGINXが `/adminer/` を `adminer:8080` に転送する。Adminerは内部ネットワークから `mariadb` に接続する。 |
| [監視サービス](srcs/requirements/bonus/monitor/monitor.py) | 起動中でも接続を受け付けないサービスを特定するため、リクエストごとに他の7サービスのTCPポートを調べる。Dockerソケットへのアクセスは不要。DB認証やページ内容は別途確認する。 |

FTPSで転送したファイルをWordPress側から読み取る。

```sh
docker compose -f srcs/docker-compose.yml exec wordpress cat /var/www/html/wp-content/uploads/check.txt
```

監視の動作を試すには、ポートフォリオを一時停止できるときに次を実行する。停止中に `/status` を再読み込みすると `static` が `false` になり、HTTP 503が返る。再開後は全項目が `true` に戻り、HTTP 200になる。

```sh
bonus() { docker compose -f srcs/docker-compose.yml -f srcs/bonus.yml "$@"; }
bonus stop static
# Reload /status in the browser.
bonus start static
make bonus-check
```
