import http from 'k6/http';
import { check } from 'k6';
import { FS, signUp, h, vehicleBody } from './common.js';
export const options = { vus: 1, iterations: 1 };
export default function () {
  const a = signUp(`a${Date.now()}@uji.test`), b = signUp(`b${Date.now()}@uji.test`);
  const own = `${FS}/users/${a.uid}/vehicles/motor1`;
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
  ];
  for (const [name, fn, want] of cases) {
    const r = fn();
    const ok = r.status === want;
    console.log(`${ok ? 'LULUS' : 'GAGAL'} | ${name} | harapan ${want} | hasil ${r.status}`);
    check(r, { [name]: () => ok });
  }
}
