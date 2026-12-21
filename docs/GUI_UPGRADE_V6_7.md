# MINI MART v6.7 GUI refinement

This package updates only Web GUI layout and the client-side prefill/presentation for inventory cost fields. The Bash backend continues to validate and calculate inventory costs.

1. Back up and install with `bash bin/install-ubuntu-source.sh /home/USER/SistemKasir-Point-of-Sale`.
2. Run `bash tests/smoke.sh`.
3. Deploy with `bash bin/deploy-web-ubuntu.sh /var/www/mini-pos`.
4. Restart Apache if needed and hard-refresh the browser with Ctrl+Shift+R.

For Stock IN, an existing moving weighted-average HPP is suggested and editable. If on-hand HPP is unavailable but batch history exists, the latest historical batch unit cost is shown as the reference and prefilled. Only when neither HPP nor batch history exists does the input remain empty and show the original selling price as a reference only; it is not used as purchase cost. For adjustment increases, current HPP or the latest historical batch reference is prefilled and editable for the new batch. For adjustment decreases, historical batch costs remain authoritative and the displayed HPP field is informational. The inventory-list JSON adds only read-only reference fields for the GUI.

No schema migration, database reset, or seed import is required.
