function inRange(lo, hi) {
  const out = [];
  for (let i = lo; i < hi; i++) out.push(i);
  return out;
}

function count(lo, hi) {
  return inRange(lo, hi).length;
}

module.exports = { inRange, count };
