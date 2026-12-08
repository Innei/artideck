const test = require('node:test');
const assert = require('node:assert/strict');
const { inRange } = require('./range.cjs');

test('starts at the lower bound', () => {
  assert.equal(inRange(1, 5)[0], 1);
});
