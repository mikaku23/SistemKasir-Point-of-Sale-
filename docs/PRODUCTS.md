# Manajemen Barang

Kode barang dibuat otomatis oleh backend Bash setelah database menetapkan ID. Format: `BRG-YY-NNN`, dengan `YY` dua digit tahun `created_at` dan `NNN` ID minimum tiga digit (ID panjang tidak dipotong). Pengguna tidak boleh memasukkan/mengubah kode secara manual.

Kontrak modul:

```text
product_create <name> <price> <min_stock>
product_list [active|inactive|all] [search] [low_stock:0|1]
product_find --id <id> | product_find --search <term> [active|inactive|all]
product_update <id> <name> <price> <min_stock>
product_delete <id>
product_restore <id>
```

Stok awal produk selalu nol dan hanya berubah melalui modul Inventory atau transaksi penjualan. `product_update` tidak mengubah `product_code` maupun `stock`.

Lihat `docs/CODE_FORMATS_V6.md` untuk format seluruh kode dan `docs/UBUNTU_UPGRADE_V6.md` untuk migrasi data lama.
