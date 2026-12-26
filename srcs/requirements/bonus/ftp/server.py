import os
import pwd
from pathlib import Path
from pyftpdlib.authorizers import DummyAuthorizer
from pyftpdlib.handlers import TLS_FTPHandler
from pyftpdlib.servers import FTPServer

root = Path("/var/www/html")
account = pwd.getpwnam("www-data")
password = Path("/run/secrets/ftp_password").read_text().strip()
handler = TLS_FTPHandler
handler.certfile = "/run/secrets/nginx_certificate"
handler.keyfile = "/run/secrets/nginx_private_key"
handler.ssl_context = handler.get_ssl_context()
handler.tls_control_required = True
handler.tls_data_required = True
handler.passive_ports = range(30000, 30006)
handler.masquerade_address = "127.0.0.1"
handler.authorizer = DummyAuthorizer()

# Set up the upload directory before WordPress finishes copying its files.
uploads = root / "wp-content" / "uploads"
for directory in (uploads.parent, uploads):
    if not directory.exists():
        directory.mkdir(exist_ok=True)
        os.chown(directory, account.pw_uid, account.pw_gid)

os.setgroups([])
os.setgid(account.pw_gid)
os.setuid(account.pw_uid)
handler.authorizer.add_user("publisher", password, str(uploads), perm="elradfmw")
FTPServer(("0.0.0.0", 2121), handler).serve_forever()
