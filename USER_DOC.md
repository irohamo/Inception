# Using Inception

NGINX receives HTTPS requests, WordPress runs the blog through PHP-FPM, and MariaDB stores posts, comments and user accounts.

## Start and stop

After the VM setup in [DEV_DOC.md](DEV_DOC.md), open a terminal in the project root.

| Command | Action |
| --- | --- |
| `make` | Build and start the site. Allow a little time for the first installation. |
| `make ps` | Show the three containers. All should be up. |
| `make check` | Check NGINX, list WordPress roles and request the site over HTTPS. Expect HTTP 200. |
| `make logs` | Show recent service messages if a check fails. |
| `make stop` / `make start` | Stop or resume services. |
| `make down` | Remove containers and network, keeping both data volumes. |

## Access

On the configured VM, open [the blog](https://skawakam.42.fr) or [the dashboard](https://skawakam.42.fr/wp-admin/). The local TLS certificate is self-signed. Compare the browser certificate fingerprint with the output below before trusting it.

```sh
openssl x509 -in secrets/skawakam.42.fr.crt -noout -fingerprint -sha256
```

If the browser cannot find the site, check that `getent hosts skawakam.42.fr` returns the configured address. The default address is 127.0.0.1 on the VM. The HTTPS check supplies its own address and can succeed even when the browser's hosts mapping is missing.

## Credentials

The initial administrator is siteowner and the subscriber is reader. Read the appropriate file locally on the VM with `cat secrets/wp_owner_password.txt` or `cat secrets/wp_user_password.txt`. Keep these files private. Change an existing password in the WordPress profile and update your private record. Editing the initial password files alone does not reset existing accounts.

Database credentials are separate. The database service reads db_root_password.txt and shares db_password.txt with WordPress. Keep the secrets directory with the volume backups. Do not publish it or the TLS private key.

<a id="site-checks"></a>
## WordPressの動作確認

VMで `make check` が通ったら、次の順にブラウザで確認する。再起動の前後で同じページを見比べられるように、投稿と固定ページのURLを控えておく。

| 操作 | 確認すること |
| --- | --- |
| [トップページ](https://skawakam.42.fr/)を開く | ポート番号を入力せずに、インストール済みのWordPressが表示される。自己署名証明書の警告が出たら[証明書の指紋](#access)を照合する。 |
| [管理画面](https://skawakam.42.fr/wp-admin/)に `siteowner` でログインし、「ユーザー一覧」を開く | `siteowner` は管理者、`reader` は購読者。初期パスワードの場所は[認証情報](#credentials)を参照。 |
| 管理者でコメントを許可した投稿を公開し、別のプライベートウィンドウで `reader` としてログインする | 投稿に `Review 42` とコメントする。承認待ちなら管理者の「コメント」で承認し、投稿者と本文を確認する。 |
| 管理者で「固定ページ」から公開済みのページを編集する | 本文に `Hello 42` を追加し、画像をアップロードして挿入する。保存して「固定ページを表示」を開き、本文と画像を確認する。 |
| [VMの再起動](DEV_DOC.md#service-checks)後に同じURLを再読み込みする | コメント、固定ページの変更、画像が残っている。 |

### ページが開けないとき

VMのリポジトリ直下で `make ps` と `make check` を実行する。`HTTPS 200` が出てブラウザだけ失敗するときは、ブラウザ側の名前解決とVMへの接続経路を確認する。VMの `127.0.0.1` はVM自身を指す。別のPCで開く場合は、そのPCからVMに届くように[接続先を設定する](DEV_DOC.md#prepare-a-dedicated-vm)。

## Optional services

Start with `make bonus` and allow WordPress to initialize. Use `make bonus-check` to check Redis and service availability. After stopping, use `make bonus` again to resume all eight services. Use `make` to switch back to the three core services.

- [Portfolio](https://skawakam.42.fr/portfolio) serves a static HTML page.
- [Adminer](https://skawakam.42.fr/adminer/) provides database access. Select MySQL, server mariadb, and use MYSQL_USER and MYSQL_DATABASE from srcs/.env with the password in secrets/db_password.txt.
- [Status](https://skawakam.42.fr/status) reports whether each internal port accepts TCP connections. A false result produces HTTP 503. This does not verify database logins or page content.
- The WordPress Redis plugin caches objects automatically. Check its status under Settings → Redis.
- On the VM, use an FTP client with explicit TLS, passive mode, host skawakam.42.fr, port 2121, user publisher and secrets/ftp_password.txt. Verify the same certificate as HTTPS. The FTP root is the WordPress uploads directory. A transferred file does not automatically create a Media Library record.

### 追加サービスの動作確認

VMのリポジトリ直下で `make bonus` → `make ps` → `make bonus-check` の順に実行する。8サービスが起動し、`Status: Connected` と `HTTPS 200` が出たら、次の操作で各機能を確認する。

| サービス | 操作と期待する結果 |
| --- | --- |
| Redis | WordPress管理画面の「設定」→「Redis」で接続状態が `Connected`、オブジェクトキャッシュが有効になっている。 |
| 静的サイト | [Portfolio](https://skawakam.42.fr/portfolio) にプロフィールが表示される。 |
| Adminer | [Adminer](https://skawakam.42.fr/adminer/) に上記のDBユーザーでログインし、`wp_posts` を開く。WordPressで編集した固定ページのタイトルを探す。 |
| FTPS | VMから `check.txt` をアップロードし、[アップロードしたファイル](https://skawakam.42.fr/wp-content/uploads/check.txt) を開く。確認後はFTPクライアントでテストファイルを削除する。 |
| 監視サービス | [Status](https://skawakam.42.fr/status) で7項目がすべて `true` になっている。障害時の表示は[監視の確認手順](DEV_DOC.md#bonus-checks)を参照。 |

基本の3サービスへ戻すには `make` を実行する。投稿と画像は両構成で共有される。
