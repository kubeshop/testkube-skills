import http from 'k6/http';
import { check, sleep } from 'k6';

export const options = {
  vus: Number(__ENV.VUS || 5),
  duration: '30s',
};

export default function () {
  const res = http.get(`${__ENV.TARGET_URL}/checkout`);
  check(res, { 'status is 200': (r) => r.status === 200 });
  sleep(1);
}
