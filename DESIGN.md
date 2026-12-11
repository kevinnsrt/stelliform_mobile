# DESIGN.md: Stelliform by Dobrak Mandiri (ERP Mobile)

Reading this as: Mobile ERP & POS operational workspace for building-material store staff (Kasir, Gudang, Finance, Owner), in a high-contrast industrial ledger style, dial ENERGY 1 / RHYTHM 2 / MOTION 1.

## 1. Identity & Character
- **Product:** Stelliform by Dobrak Mandiri (`TB. Dobrak Mandiri`), sistem operasional ritel bahan bangunan, gudang, pengantaran armada, dan akuntansi toko.
- **Personality:** Tegas, fungsional, padat informasi, mudah dipindai di bawah cahaya toko/gudang yang terang maupun ruang kantor minim cahaya.
- **Dials:** `ENERGY 1 / RHYTHM 2 / MOTION 1`
  - `ENERGY 1`: Tenang dan otoritatif; kontras tipografi dan angka menjadi pusat perhatian, bukan dekorasi visual.
  - `RHYTHM 2`: Konsisten pada daftar/tabel operasional dengan satu titik fokus utama (*focal point*) di setiap layar (Total Tagihan POS, Laba Bersih P&L, Ringkasan Finansial Owner, Aksi Klaim/POD Kurir).
  - `MOTION 1`: Umpan balik sentuh/fokus instan tanpa animasi berulang (*endless loop*), menghormati pengaturan *reduced motion* perangkat.
- **Identity Motif:** *Industrial Ledger Surface*: kartu datar berbatas `1px` tajam tanpa bayangan mengambang, angka monospasi proporsional (`FontFeature.tabularFigures()`) untuk seluruh nominal Rupiah, SKU, dan kuantitas stok, serta lencana status bersudut tegas (`6px`) yang selalu memadukan warna semantik dengan teks/ikon eksplisit.

## 2. Color System (WCAG AA Verified >= 4.5:1 Text, >= 3.0:1 Controls)
 Maksimal 2 warna inti netral (batu/obsidian) + 1 aksen utama (Industrial Teal/Mint), ditambah token status semantik fungsional:
- **Light Mode:**
  - Background `#F6F8FA`, Surface `#FFFFFF`, Surface Muted `#EEF2F6`
  - Text Primary `#0F172A` (17.4:1), Text Secondary `#334155` (10.3:1), Text Muted `#526071` (6.3:1)
  - Accent Primary `#0F766E` dengan teks `#FFFFFF` (5.47:1)
  - Border `#CBD5E1`, Control Border `#64748B` (4.76:1 terhadap surface)
  - Semantic: Success `#166534`, Warning `#92400E`, Danger `#B91C1C`, Info `#0369A1` (seluruhnya >= 4.98:1 di atas soft fill 12%)
- **Dark Mode:**
  - Background `#0B0F17`, Surface `#131B2B`, Surface Muted `#1A2438`
  - Text Primary `#F8FAFC` (17.1:1), Text Secondary `#CBD5E1` (11.5:1), Text Muted `#94A3B8` (5.7:1)
  - Accent Primary `#2DD4BF` dengan teks `#042F2E` (7.77:1)
  - Border `#293548`, Control Border `#64748B` (3.62:1 terhadap surface)
  - Semantic: Success `#4ADE80`, Warning `#FBBF24`, Danger `#FCA5A5`, Info `#38BDF8` (seluruhnya >= 6.17:1 di atas soft fill 14%)

## 3. One-Line Design Decisions (R-31)
- **Mengapa palet Industrial Teal & Slate/Obsidian?** Menjaga keterbacaan tinggi (>= 4.5:1) di area gudang terbuka maupun meja kasir tanpa silau warna neon generik.
- **Mengapa elevasi datar dengan border 1px?** Memisahkan puluhan baris SKU, PO, dan jurnal kas secara tajam tanpa efek kartu melayang yang memakan ruang layar ponsel.
- **Mengapa variasi radius 6px / 10px / 12px?** Membedakan fungsi elemen secara instan: `6px` untuk label status/SKU, `10px` untuk kontrol interaktif dan input, `12px` untuk kontainer seksi.
- **Mengapa angka tabular (`tabularFigures`)?** Memastikan kolom harga Rupiah, subtotal, dan kuantitas material sejajar vertikal saat dipindai cepat oleh kasir dan tim finance.
- **Mengapa navigasi dikelompokkan per divisi di Drawer?** Memudahkan Owner dan staf lintas fungsi menemukan modul kerja tanpa memindai daftar rata yang berulang.
- **Mengapa target sentuh minimal 46-48px?** Mencegah salah tekan oleh petugas gudang dan kasir saat bekerja cepat menggunakan satu tangan di layar ponsel sempit.
