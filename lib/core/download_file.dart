// Unduh berkas teks di web; di platform lain kembalikan false agar
// pemanggil memakai jalan lain (salin ke clipboard).
export 'download_file_stub.dart'
    if (dart.library.js_interop) 'download_file_web.dart';
