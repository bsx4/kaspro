// =====================================================================
//  KONFIGURASI KAS PROYEK
//  Ambil dua nilai di bawah dari Supabase:
//  Project Settings → API (atau Data API) → Project URL dan anon/publishable key.
//  Kunci "anon" memang aman dipasang di sini; data tetap dilindungi
//  oleh aturan akses (Row Level Security) di database.
//  JANGAN pernah memasang kunci "service_role" / "secret" di file ini.
// =====================================================================
window.KAS_CONFIG = {
  SUPABASE_URL: 'https://hfsnejrdmuuvfdhbcaep.supabase.co/rest/v1/',
  SUPABASE_ANON_KEY: 'sb_publishable__mjVS8MHWitm42TvASLTeQ_5O5nzO8A',
  NAMA_APLIKASI: 'Kas Proyek'
};
