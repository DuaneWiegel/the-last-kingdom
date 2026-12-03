(function (root) {
  'use strict';

  var U = {};

  U.clamp = function (v, a, b) { return v < a ? a : (v > b ? b : v); };
  U.lerp = function (a, b, t) { return a + (b - a) * t; };
  U.dist = function (ax, ay, bx, by) { var dx = bx - ax, dy = by - ay; return Math.sqrt(dx * dx + dy * dy); };
  U.dist2 = function (ax, ay, bx, by) { var dx = bx - ax, dy = by - ay; return dx * dx + dy * dy; };
  U.sign = function (v) { return v < 0 ? -1 : (v > 0 ? 1 : 0); };
  U.approach = function (cur, target, step) {
    if (cur < target) return Math.min(cur + step, target);
    return Math.max(cur - step, target);
  };

  U.now = function () { return Date.now(); };

  U.seed = function (s) {
    var a = (s >>> 0) || 1;
    return function () {
      a |= 0; a = (a + 0x6D2B79F5) | 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  };

  U.hash = function (str) {
    var h = 2166136261 >>> 0;
    for (var i = 0; i < str.length; i++) {
      h ^= str.charCodeAt(i);
      h = Math.imul(h, 16777619);
    }
    return h >>> 0;
  };

  U.pick = function (rnd, arr) { return arr[Math.floor(rnd() * arr.length) % arr.length]; };

  U.shuffle = function (rnd, arr) {
    var a = arr.slice();
    for (var i = a.length - 1; i > 0; i--) {
      var j = Math.floor(rnd() * (i + 1));
      var t = a[i]; a[i] = a[j]; a[j] = t;
    }
    return a;
  };

  U.fmt = function (n) {
    n = Math.floor(n);
    var neg = n < 0;
    if (neg) n = -n;
    var s;
    if (n >= 1e9) s = (n / 1e9).toFixed(n >= 1e10 ? 0 : 1) + 'B';
    else if (n >= 1e6) s = (n / 1e6).toFixed(n >= 1e7 ? 0 : 1) + 'M';
    else if (n >= 1e4) s = (n / 1e3).toFixed(n >= 1e5 ? 0 : 1) + 'K';
    else s = String(n);
    return (neg ? '-' : '') + s;
  };

  U.timeStr = function (seconds) {
    var s = Math.max(0, Math.ceil(seconds));
    if (s < 60) return s + 's';
    var m = Math.floor(s / 60), rem = s % 60;
    if (m < 60) return rem ? (m + 'm ' + rem + 's') : (m + 'm');
    var h = Math.floor(m / 60);
    m = m % 60;
    if (h < 24) return m ? (h + 'h ' + m + 'm') : (h + 'h');
    var d = Math.floor(h / 24);
    return (d + 'd ' + (h % 24) + 'h');
  };

  U.pct = function (v) { return Math.round(v * 100) + '%'; };

  U.uid = (function () {
    var n = 0;
    return function (prefix) { n += 1; return (prefix || 'e') + n; };
  })();

  U.copy = function (o) { return JSON.parse(JSON.stringify(o)); };

  U.roman = function (n) {
    var map = [[10, 'X'], [9, 'IX'], [5, 'V'], [4, 'IV'], [1, 'I']];
    var out = '';
    for (var i = 0; i < map.length; i++) {
      while (n >= map[i][0]) { out += map[i][1]; n -= map[i][0]; }
    }
    return out || '-';
  };

  U.romanLite = function (n) { return n <= 3 ? U.roman(n) : String(n); };

  root.U = U;
})(typeof window !== 'undefined' ? window : globalThis);
