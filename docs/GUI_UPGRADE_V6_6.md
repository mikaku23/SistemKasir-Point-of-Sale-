# MINI MART v6.6 GUI upgrade

This release is based on source v6.4 and updates the Web GUI only. CLI menus and shared Bash business modules are intentionally unchanged.

1. Back up the source directory and keep `config/database.conf` and `storage/sessions`.
2. Install the package using `bash bin/install-ubuntu-source.sh /home/haliq/SistemKasir-Point-of-Sale`.
3. Run `bash tests/smoke.sh` from the source directory.
4. Deploy GUI with `bash bin/deploy-web-ubuntu.sh /var/www/mini-pos`.
5. Open `http://mini-pos.local/login.html` and hard-refresh with Ctrl+Shift+R.

No database migration or reset is required. The package does not include local database credentials or session files.
