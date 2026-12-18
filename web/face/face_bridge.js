/* MYAMANAH face engine bridge — loads face-api models locally and exposes
   window.myFace.init() / window.myFace.describe(base64) returning JSON strings. */
(function () {
  'use strict';

  var MODELS = (window.myFaceModelsPath || 'face/models');
  var SCRIPT = (window.myFaceApiScript || 'face/face-api.js');
  var OPTIONS = { inputSize: 416, scoreThreshold: 0.38 };
  var state = { ready: false, loading: null, error: null, script: null };

  function loadScript() {
    if (typeof faceapi !== 'undefined') return Promise.resolve();
    if (state.script) return state.script;
    state.script = new Promise(function (resolve, reject) {
      var el = document.createElement('script');
      el.src = SCRIPT;
      el.async = true;
      el.onload = function () { resolve(); };
      el.onerror = function () { state.script = null; reject(new Error('faceapi-script')); };
      document.head.appendChild(el);
    });
    return state.script;
  }

  function init() {
    if (state.ready) return Promise.resolve(JSON.stringify({ ok: true, cached: true }));
    if (state.loading) return state.loading;
    state.loading = loadScript()
      .then(function () {
        if (typeof faceapi === 'undefined') throw new Error('faceapi missing');
        return Promise.all([
          faceapi.nets.tinyFaceDetector.loadFromUri(MODELS),
          faceapi.nets.faceLandmark68Net.loadFromUri(MODELS),
          faceapi.nets.faceRecognitionNet.loadFromUri(MODELS)
        ]);
      })
      .then(function () {
        state.ready = true;
        state.error = null;
        return JSON.stringify({ ok: true });
      })
      .catch(function (error) {
        state.script = null;
        state.loading = null;
        state.error = String(error && error.message ? error.message : error);
        return JSON.stringify({ ok: false, error: 'engine', detail: state.error });
      });
    return state.loading;
  }

  function loadImage(base64) {
    return new Promise(function (resolve, reject) {
      var image = new Image();
      image.onload = function () { resolve(image); };
      image.onerror = function () { reject(new Error('image')); };
      image.src = base64.indexOf('data:') === 0 ? base64 : 'data:image/jpeg;base64,' + base64;
    });
  }

  function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }

  function centroid(points) {
    var x = 0, y = 0;
    for (var i = 0; i < points.length; i++) { x += points[i].x; y += points[i].y; }
    return { x: x / points.length, y: y / points.length };
  }

  function grayBox(gray, width, height, box) {
    var x0 = clamp(Math.round(box.x), 0, width - 1);
    var y0 = clamp(Math.round(box.y), 0, height - 1);
    var x1 = clamp(Math.round(box.x + box.w), x0 + 1, width);
    var y1 = clamp(Math.round(box.y + box.h), y0 + 1, height);
    var values = [];
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) values.push(gray[y * width + x]);
    }
    return values;
  }

  function stats(values) {
    if (!values.length) return { mean: 0, sd: 0 };
    var sum = 0;
    for (var i = 0; i < values.length; i++) sum += values[i];
    var mean = sum / values.length;
    var sq = 0;
    for (var j = 0; j < values.length; j++) { var d = values[j] - mean; sq += d * d; }
    return { mean: mean, sd: Math.sqrt(sq / values.length) };
  }

  function edgeDensity(gray, width, box) {
    var x0 = clamp(Math.round(box.x), 1, width - 2);
    var x1 = clamp(Math.round(box.x + box.w), x0, width - 2);
    var sum = 0, count = 0;
    for (var y = Math.max(1, Math.round(box.y)); y < Math.round(box.y + box.h); y++) {
      for (var x = x0; x < x1; x++) {
        var i = y * width + x;
        var gx = gray[i + 1] - gray[i - 1];
        var gy = gray[i + width] - gray[i - width];
        sum += Math.sqrt(gx * gx + gy * gy);
        count++;
      }
    }
    return count ? sum / count : 0;
  }

  function laplacianVariance(gray, width, height, box) {
    var values = grayBox(gray, width, height, box);
    var bw = Math.max(1, Math.round(box.w));
    var bh = Math.max(1, Math.round(box.h));
    if (values.length < bw * bh || bw < 3 || bh < 3) return 0;
    var sum = 0, sq = 0, n = 0;
    for (var y = 1; y < bh - 1; y++) {
      for (var x = 1; x < bw - 1; x++) {
        var i = y * bw + x;
        var lap = 4 * values[i] - values[i - 1] - values[i + 1] - values[i - bw] - values[i + bw];
        sum += lap; sq += lap * lap; n++;
      }
    }
    if (!n) return 0;
    var mean = sum / n;
    return sq / n - mean * mean;
  }

  function describe(base64) {
    return init()
      .then(function (status) {
        var parsed = JSON.parse(status);
        if (!parsed.ok) return status;
        if (typeof faceapi === 'undefined') {
          return JSON.stringify({ ok: false, error: 'engine', detail: 'faceapi missing' });
        }
        return loadImage(base64).then(function (image) {
          return faceapi
            .detectAllFaces(image, new faceapi.TinyFaceDetectorOptions(OPTIONS))
            .withFaceLandmarks()
            .withFaceDescriptors()
            .then(function (results) {
              if (!results.length) return JSON.stringify({ ok: false, error: 'no-face' });
              if (results.length > 1) {
                return JSON.stringify({ ok: false, error: 'multi-face', count: results.length });
              }
              var result = results[0];
              var detection = result.detection;
              var box = detection.box;
              var imgW = image.naturalWidth || image.width;
              var imgH = image.naturalHeight || image.height;

              var canvas = document.createElement('canvas');
              canvas.width = imgW;
              canvas.height = imgH;
              var ctx = canvas.getContext('2d');
              ctx.drawImage(image, 0, 0, imgW, imgH);
              var frame = ctx.getImageData(0, 0, imgW, imgH).data;
              var gray = new Float32Array(imgW * imgH);
              for (var i = 0, p = 0; i < gray.length; i++, p += 4) {
                gray[i] = 0.299 * frame[p] + 0.587 * frame[p + 1] + 0.114 * frame[p + 2];
              }

              var faceVals = grayBox(gray, imgW, imgH, { x: box.x, y: box.y, w: box.width, h: box.height });
              var faceStats = stats(faceVals);
              var brightness = faceStats.mean / 255;
              var sharpness = laplacianVariance(gray, imgW, imgH, { x: box.x, y: box.y, w: box.width, h: box.height });

              var pts = result.landmarks.positions;
              var rightEye = centroid(pts.slice(36, 42));
              var leftEye = centroid(pts.slice(42, 48));
              var eyeMid = { x: (leftEye.x + rightEye.x) / 2, y: (leftEye.y + rightEye.y) / 2 };
              var eyeSpan = Math.max(1, Math.abs(rightEye.x - leftEye.x));
              var noseTip = pts[30];
              var yaw = ((noseTip.x - eyeMid.x) / eyeSpan) * 100;
              var roll = (Math.atan2(rightEye.y - leftEye.y, rightEye.x - leftEye.x) * 180) / Math.PI;

              var eyeBox = {
                x: Math.min(rightEye.x, leftEye.x) - eyeSpan * 0.25,
                y: Math.min(rightEye.y, leftEye.y) - eyeSpan * 0.25,
                w: eyeSpan * 1.5,
                h: eyeSpan * 0.6
              };
              var cheekBox = {
                x: eyeBox.x,
                y: eyeMid.y + eyeSpan * 0.35,
                w: eyeBox.w,
                h: eyeSpan * 0.7
              };
              var eyeEdges = edgeDensity(gray, imgW, eyeBox);
              var cheekEdges = edgeDensity(gray, imgW, cheekBox) + 0.5;
              var glasses = eyeEdges / cheekEdges > 1.55 && eyeEdges > 9;

              var mouthPts = pts.slice(48, 68);
              var mouthBox = (function () {
                var xs = mouthPts.map(function (p) { return p.x; });
                var ys = mouthPts.map(function (p) { return p.y; });
                var x0 = Math.min.apply(null, xs), x1 = Math.max.apply(null, xs);
                var y0 = Math.min.apply(null, ys), y1 = Math.max.apply(null, ys);
                return { x: x0, y: y0, w: Math.max(2, x1 - x0), h: Math.max(2, y1 - y0) };
              })();
              var mouthStats = stats(grayBox(gray, imgW, imgH, mouthBox));
              var cheekStats = stats(grayBox(gray, imgW, imgH, cheekBox));
              var mask = cheekStats.sd > 6 && mouthStats.sd / cheekStats.sd < 0.55;

              var faceRatio = Math.min(box.width / imgW, box.height / imgH);
              var warnings = [];
              if (glasses) warnings.push('glasses');
              if (mask) warnings.push('mask');
              if (Math.abs(yaw) > 22) warnings.push('yaw');
              if (brightness < 0.22) warnings.push('dark');
              if (brightness > 0.88) warnings.push('bright');
              if (sharpness < 8) warnings.push('blur');
              if (faceRatio < 0.16) warnings.push('far');

              return JSON.stringify({
                ok: true,
                descriptor: Array.prototype.slice.call(result.descriptor),
                score: detection.score,
                faceRatio: faceRatio,
                brightness: brightness,
                sharpness: sharpness,
                yaw: yaw,
                roll: roll,
                glasses: glasses,
                mask: mask,
                warnings: warnings
              });
            });
        });
      })
      .catch(function (error) {
        return JSON.stringify({ ok: false, error: 'engine', detail: String(error && error.message ? error.message : error) });
      });
  }

  window.myFace = { init: init, describe: describe };
})();
