import http from 'k6/http';
export const FS = 'http://127.0.0.1:8080/v1/projects/demo-motocare/databases/(default)/documents';
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key';
export function signUp(email) {
  const r = http.post(AUTH, JSON.stringify({ email, password: 'rahasia123', returnSecureToken: true }),
    { headers: { 'Content-Type': 'application/json' } });
  const b = r.json(); return { uid: b.localId, token: b.idToken };
}
export const h = (t) => ({ headers: Object.assign({ 'Content-Type': 'application/json' }, t ? { Authorization: 'Bearer ' + t } : {}) });
export const vehicleBody = JSON.stringify({ fields: {
  name: { stringValue: 'Motor Uji' }, brand: { stringValue: 'Honda' },
  currentOdometer: { integerValue: '12500' }, usage: { stringValue: 'harian' } } });
