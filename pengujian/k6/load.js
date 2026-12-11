import http from 'k6/http';
import { check, sleep } from 'k6';
import { FS, signUp, h, vehicleBody } from './common.js';
export const options = { vus: Number(__ENV.VUS || 1), duration: '30s' };
export function setup() {
  const a = signUp(`load${Date.now()}@uji.test`);
  http.patch(`${FS}/users/${a.uid}/vehicles/motor1`, vehicleBody, h(a.token));
  return a;
}
export default function (a) {
  const r = http.get(`${FS}/users/${a.uid}/vehicles/motor1`, h(a.token), { tags: { name: 'baca_motor' } });
  check(r, {
    'Status HTTP 200': (x) => x.status === 200,
    'Data motor terbaca': (x) => x.status === 200 && x.json('fields.currentOdometer.integerValue') === '12500',
  });
  sleep(1);
}
