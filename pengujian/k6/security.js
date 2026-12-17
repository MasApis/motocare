import http from 'k6/http';
import { check } from 'k6';
import { FS, signUp, h, vehicleBody } from './common.js';
export const options = { vus: 1, iterations: 1 };
export default function () {
  const a = signUp(`a${Date.now()}@uji.test`), b = signUp(`b${Date.now()}@uji.test`);
  const adm = signUp(`admin${Date.now()}@uji.test`);
  // Tandai akun admin seperti di Firebase Console (token "owner" melewati rules di emulator).
  http.patch(`${FS}/admins/${adm.uid}`, JSON.stringify({ fields: { role: { stringValue: 'admin' } } }), h('owner'));
  const own = `${FS}/users/${a.uid}/vehicles/motor1`;
  const userA = `${FS}/users/${a.uid}`;
  const field = (name, value) => JSON.stringify({ fields: { [name]: value } });
  const mask = (url, name) => `${url}?updateMask.fieldPaths=${name}`;
  const profileA = JSON.stringify({ fields: { email: { stringValue: 'a@uji.test' }, displayName: { stringValue: 'Pengguna A' } } });
  const cases = [
    ['1. Tanpa login membaca data pengguna', () => http.get(own, h()), 403],
    ['2. Tanpa login menulis data pengguna', () => http.patch(own, vehicleBody, h()), 403],
    ['3. Pemilik (A) menyimpan data motornya', () => http.patch(own, vehicleBody, h(a.token)), 200],
    ['4. Pemilik (A) membaca data motornya', () => http.get(own, h(a.token)), 200],
    ['5. Pemilik (A) menulis komponen motornya', () => http.patch(`${own}/components/oli`, JSON.stringify({fields:{name:{stringValue:'Oli'}}}), h(a.token)), 200],
    ['6. Akun lain (B) membaca motor milik A', () => http.get(own, h(b.token)), 403],
    ['7. Akun lain (B) mengubah motor milik A', () => http.patch(own, vehicleBody, h(b.token)), 403],
    ['8. Akun lain (B) melihat daftar motor A', () => http.get(`${FS}/users/${a.uid}/vehicles`, h(b.token)), 403],
    ['9. Akun lain (B) menghapus motor milik A', () => http.del(own, null, h(b.token)), 403],
    ['10. Akun lain (B) membaca riwayat servis A', () => http.get(`${FS}/users/${a.uid}/vehicles/motor1/serviceRecords`, h(b.token)), 403],
    ['11. Pemilik membaca koleksi di luar /users', () => http.get(`${FS}/config/global`, h(a.token)), 403],
    // --- Profil (F9) dan admin (F10) ---
    ['12. Pemilik (A) menyimpan profilnya (nama, email)', () => http.patch(userA, profileA, h(a.token)), 200],
    ['13. Pemilik (A) menonaktifkan/mengubah status sendiri', () => http.patch(mask(userA, 'disabled'), field('disabled', { booleanValue: false }), h(a.token)), 403],
    ['14. Bukan admin (B) membaca daftar pengguna', () => http.get(`${FS}/users`, h(b.token)), 403],
    ['15. Bukan admin (B) menonaktifkan akun A', () => http.patch(mask(userA, 'disabled'), field('disabled', { booleanValue: true }), h(b.token)), 403],
    ['16. Admin membaca status admin miliknya', () => http.get(`${FS}/admins/${adm.uid}`, h(adm.token)), 200],
    ['17. Akun lain (B) membaca data admin', () => http.get(`${FS}/admins/${adm.uid}`, h(b.token)), 403],
    ['18. Akun (B) mendaftarkan dirinya sebagai admin', () => http.patch(`${FS}/admins/${b.uid}`, field('role', { stringValue: 'admin' }), h(b.token)), 403],
    ['19. Admin membaca daftar pengguna', () => http.get(`${FS}/users`, h(adm.token)), 200],
    ['20. Admin membaca data motor milik A', () => http.get(own, h(adm.token)), 403],
    ['21. Admin mengubah nama A', () => http.patch(mask(userA, 'displayName'), field('displayName', { stringValue: 'Diubah' }), h(adm.token)), 403],
    ['22. Admin menonaktifkan akun A', () => http.patch(mask(userA, 'disabled'), field('disabled', { booleanValue: true }), h(adm.token)), 200],
    ['23. A (nonaktif) membaca data motornya', () => http.get(own, h(a.token)), 403],
    ['24. A (nonaktif) mengaktifkan dirinya kembali', () => http.patch(mask(userA, 'disabled'), field('disabled', { booleanValue: false }), h(a.token)), 403],
    ['25. A (nonaktif) masih bisa membaca profilnya', () => http.get(userA, h(a.token)), 200],
    ['26. Admin mengaktifkan kembali akun A', () => http.patch(mask(userA, 'disabled'), field('disabled', { booleanValue: false }), h(adm.token)), 200],
    ['27. A (aktif lagi) membaca data motornya', () => http.get(own, h(a.token)), 200],
  ];
  for (const [name, fn, want] of cases) {
    const r = fn();
    const ok = r.status === want;
    console.log(`${ok ? 'LULUS' : 'GAGAL'} | ${name} | harapan ${want} | hasil ${r.status}`);
    check(r, { [name]: () => ok });
  }
}
