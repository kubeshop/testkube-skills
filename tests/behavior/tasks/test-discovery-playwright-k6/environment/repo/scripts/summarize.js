// Prints the slowest requests from a k6 JSON summary. This is a Node script,
// not a k6 test: it imports nothing from k6.
const fs = require('fs');

const k6Summary = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const slowest = Object.entries(k6Summary.metrics || {})
  .filter(([name]) => name.startsWith('http_req_duration'))
  .map(([name, metric]) => `${name}: p95 ${metric.values['p(95)']} ms`);

console.log(slowest.join('\n'));
