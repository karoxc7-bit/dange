/**
 * Dengsazi Pro — studio Web Audio engine
 * Spectral noise cancellation (profile + subtraction) for clean tilawah.
 */
(function () {
  'use strict';

  const Engine = {
    ctx: null,
    originalBuffer: null,
    buffer: null,
    source: null,
    nodes: null,
    playing: false,
    loop: false,
    // Hold-to-hear-original: live FX off + play from originalBuffer.
    fxBypass: false,
    _bypassSavedBuffer: null,
    startCtxTime: 0,
    offsetSec: 0,
    settings: null,
    denoiseTimer: null,
    denoiseToken: 0,
    denoiseBusy: false,
    pendingDenoise: false,
    denoiseReady: false,
    lastDenoiseMs: 0,
    lastNoiseKey: '',
    lastReverbKey: '',
    // Measured noise fingerprint of the loaded file (AI Smart Mode input).
    noiseProfile: null,
    exportStage: '',
    exportProgress: 0,
  };

  function ensureCtx() {
    if (!Engine.ctx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      Engine.ctx = new AC();
      buildGraph();
      installGestureUnlock();
    }
    return Engine.ctx;
  }

  const IS_IOS =
    /iP(hone|ad|od)/.test(navigator.userAgent) ||
    (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);

  function withTimeout(promise, ms, message) {
    let timer = null;
    const guard = new Promise((_, reject) => {
      timer = setTimeout(() => reject(new Error(message)), ms);
    });
    return Promise.race([promise, guard]).finally(() => clearTimeout(timer));
  }

  function looksLikeVideoFile(file) {
    if (!file) return false;
    if (file.type && file.type.startsWith('video/')) return true;
    return /\.(mp4|mov|webm|mkv|avi|m4v|3gp|mpeg|mpg|qt)$/i.test(
      file.name || '',
    );
  }

  /**
   * Safari can only decode video containers (.mov/.mp4) inside a <video>
   * element, so pick the tag by container and keep it in the DOM — iOS ignores
   * detached elements and never fires loadedmetadata for them.
   *
   * The element must also stay inside the viewport with a non-zero box: iOS
   * throttles off-screen video and silently plays it without audio.
   */
  function createMediaEl(file) {
    const el = looksLikeVideoFile(file)
      ? document.createElement('video')
      : document.createElement('audio');
    if (el.tagName === 'VIDEO') {
      el.playsInline = true;
      el.setAttribute('playsinline', '');
      el.setAttribute('webkit-playsinline', '');
      el.disablePictureInPicture = true;
    }
    el.preload = 'auto';
    el.controls = false;
    el.muted = false;
    el.volume = 1;
    el.setAttribute('x-webkit-airplay', 'deny');
    el.style.position = 'fixed';
    el.style.right = '0';
    el.style.bottom = '0';
    el.style.width = '3px';
    el.style.height = '3px';
    el.style.minWidth = '3px';
    el.style.minHeight = '3px';
    el.style.opacity = '0.01';
    el.style.zIndex = '0';
    el.style.pointerEvents = 'none';
    document.body.appendChild(el);
    return el;
  }

  /**
   * iOS only lets an AudioContext start from a real touch, and the file-input
   * change event does not count. Latch onto the first gesture instead.
   */
  function installGestureUnlock() {
    if (Engine._unlockInstalled) return;
    Engine._unlockInstalled = true;
    const unlock = () => {
      try {
        const ctx = Engine.ctx;
        if (ctx && ctx.state === 'suspended') ctx.resume();
      } catch (_) {}
    };
    const events = ['touchend', 'touchstart', 'pointerdown', 'mousedown', 'keydown'];
    events.forEach((n) =>
      document.addEventListener(n, unlock, { capture: true, passive: true }),
    );
  }

  /** iOS never fires a single reliable "ready" event — accept the first of many. */
  function waitForMediaReady(el, timeoutMs, message) {
    return withTimeout(
      new Promise((resolve, reject) => {
        let settled = false;
        const events = [
          'loadedmetadata',
          'loadeddata',
          'canplay',
          'durationchange',
        ];
        const cleanup = () => {
          events.forEach((n) => el.removeEventListener(n, onOk));
          el.removeEventListener('error', onErr);
        };
        const onOk = () => {
          if (settled) return;
          if (!(el.duration > 0) && el.readyState < 1) return;
          settled = true;
          cleanup();
          resolve();
        };
        const onErr = () => {
          if (settled) return;
          settled = true;
          cleanup();
          reject(new Error(message));
        };
        events.forEach((n) => el.addEventListener(n, onOk));
        el.addEventListener('error', onErr);
        try {
          el.load();
        } catch (_) {}
        if (el.readyState >= 1) onOk();
      }),
      timeoutMs,
      message,
    );
  }

  /**
   * Some iOS builds hand back a silent MediaElementAudioSourceNode for blob
   * media. Nothing throws, so watch the analyser and rebuild the element
   * outside the FX graph when the signal never arrives.
   */
  function watchForSilentGraph() {
    if (Engine._silenceTimer) clearInterval(Engine._silenceTimer);
    if (Engine.graphBypassed) return;
    const startedAt = Date.now();
    let quietMs = 0;
    let lastTime = -1;
    Engine._silenceTimer = setInterval(() => {
      const el = Engine.mediaEl;
      if (!el || !Engine.playing || Engine.graphBypassed) {
        clearInterval(Engine._silenceTimer);
        Engine._silenceTimer = null;
        return;
      }
      const level = analyserInstant(
        Engine.nodes && Engine.nodes.analyser,
        Engine._meterBuf,
      );
      const advancing = el.currentTime > lastTime + 0.05;
      lastTime = el.currentTime;
      if (level > 0.0012) {
        clearInterval(Engine._silenceTimer);
        Engine._silenceTimer = null;
        return;
      }
      if (advancing && el.currentTime > 1.5) quietMs += 250;
      if (quietMs >= 4500 || Date.now() - startedAt > 12000) {
        clearInterval(Engine._silenceTimer);
        Engine._silenceTimer = null;
        bypassGraphPlayback().catch(() => {});
      }
    }, 250);
  }

  /** Replay through a plain element so audio reaches the speakers (no live FX). */
  async function bypassGraphPlayback() {
    const file = Engine.sourceFile;
    const old = Engine.mediaEl;
    if (!file || !old || Engine.graphBypassed) return;
    const at = old.currentTime || 0;

    try {
      old.pause();
      old.removeAttribute('src');
      old.load();
      if (old.parentNode) old.parentNode.removeChild(old);
    } catch (_) {}
    if (Engine.mediaSource) {
      try {
        Engine.mediaSource.disconnect();
      } catch (_) {}
      Engine.mediaSource = null;
    }
    if (Engine.mediaUrl) {
      try {
        URL.revokeObjectURL(Engine.mediaUrl);
      } catch (_) {}
    }

    Engine.graphBypassed = true;
    Engine.mediaUrl = URL.createObjectURL(file);
    const el = createMediaEl(file);
    el.src = Engine.mediaUrl;
    Engine.mediaEl = el;
    await waitForMediaReady(el, 20000, 'نەتوانرا دەنگ بگەیەنرێت');
    try {
      el.currentTime = at;
    } catch (_) {}
    el.onended = () => {
      Engine.playing = false;
      Engine.offsetSec = 0;
    };
    try {
      await el.play();
      Engine.playing = true;
    } catch (_) {
      Engine.playing = false;
    }
  }

  function dbToLin(db) {
    return Math.pow(10, db / 20);
  }

  function clamp01(v) {
    return Math.max(0, Math.min(1, Number(v) || 0));
  }

  // Coarse steps: knob drags only rebuild the impulse a few times, not per pixel.
  function makeReverbKey(sampleRate, size, decay, damping) {
    return [
      Math.round(sampleRate || 44100),
      Math.round(clamp01(size) * 24),
      Math.round(clamp01(decay) * 24),
      Math.round(clamp01(damping) * 24),
    ].join(':');
  }

  /**
   * Studio-grade stereo impulse response:
   * - true T60 exponential envelope (like hardware units)
   * - frequency-dependent decay: highs die faster than lows, like real rooms
   * - fully decorrelated L/R noise for wide, natural stereo
   * - built-in early reflection cluster with room-size spacing
   */
  function buildReverbImpulse(ctx, size, decay, damping) {
    const sr = Math.max(22050, ctx.sampleRate || 44100);
    const room = clamp01(size);
    const tail = clamp01(decay);
    const damp = clamp01(damping);

    // T60 up to ~9.5s at full decay in a big hall (world-class plate/hall range).
    const t60 = lerp(0.55, 9.5, tail) * lerp(0.82, 1.3, room);
    const tailSec = Math.min(10, t60 * 1.05);
    const length = Math.max(64, Math.floor(sr * tailSec));

    // Multi-band decay like high-end algorithmic units: the low body of the
    // room rings longer, the brilliance dies first. This is what makes real
    // halls sound "warm" instead of "hissy".
    const envKLow = 6.9078 / Math.max(0.12, t60 * 1.18);
    const envKHigh = 6.9078 / Math.max(0.08, t60 * lerp(0.62, 0.34, damp));

    // Split point between the two bands (one-pole crossover).
    const splitK = lerp(0.34, 0.12, damp);
    const dcK = 18 / sr; // DC blocker pole
    const brightAmt = lerp(0.85, 0.4, damp);

    // Early reflections: sparse taps spread across the first 12–95ms.
    const earlyEnd = Math.floor(sr * lerp(0.012, 0.095, room));
    const tapCount = 8;

    const ir = ctx.createBuffer(2, length, sr);
    for (let ch = 0; ch < 2; ch++) {
      const data = ir.getChannelData(ch);
      let lp = 0;
      let dc = 0;

      for (let i = 0; i < length; i++) {
        const t = i / sr;

        // Gaussian-ish noise (two uniforms) — smoother, less gritty texture.
        const noise = (Math.random() + Math.random() - 1) * 1.2;

        // One-pole crossover: lp = body, (noise - lp) = brilliance.
        lp += (noise - lp) * splitK;
        const body = lp * Math.exp(-envKLow * t);
        const shine = (noise - lp) * Math.exp(-envKHigh * t) * brightAmt;

        // DC blocker keeps the low end tight instead of rumbling.
        const y = body + shine;
        dc += (y - dc) * dcK;
        data[i] = y - dc;
      }

      // Early reflections — deterministic per channel, slightly offset L/R.
      let seed = ch === 0 ? 1234567 : 7654321;
      const rand = () => {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        return seed / 0x7fffffff;
      };
      for (let tap = 0; tap < tapCount; tap++) {
        const frac = (tap + 0.35 + rand() * 0.5) / tapCount;
        const pos = Math.floor(earlyEnd * frac);
        if (pos >= length) break;
        const g = (1 - frac * 0.75) * (rand() > 0.5 ? 1 : -1) * 0.8;
        data[pos] += g;
        // A touch of diffusion right after each reflection.
        for (let s = 1; s < 24 && pos + s < length; s++) {
          data[pos + s] += g * Math.exp(-s * 0.35) * (rand() * 2 - 1) * 0.4;
        }
      }
    }

    // RMS-based level match so decay/size changes don't jump in loudness.
    let energy = 0;
    for (let ch = 0; ch < 2; ch++) {
      const data = ir.getChannelData(ch);
      for (let i = 0; i < data.length; i++) energy += data[i] * data[i];
    }
    const rms = Math.sqrt(energy / (length * 2));
    const norm = rms > 1e-8 ? 0.062 / rms : 1;
    for (let ch = 0; ch < 2; ch++) {
      const data = ir.getChannelData(ch);
      for (let i = 0; i < data.length; i++) data[i] *= norm;
    }

    return ir;
  }

  /**
   * Debounced rebuild: generating a 10s stereo IR takes tens of ms, so doing it
   * on every knob tick makes the UI stutter. Keep the old impulse until the
   * new one is ready.
   */
  function ensureLiveReverbImpulse(size, decay, damping) {
    const n = Engine.nodes;
    const ctx = Engine.ctx;
    if (!n || !ctx || !n.revConvolver) return;

    const key = makeReverbKey(ctx.sampleRate, size, decay, damping);
    if (Engine.lastReverbKey === key && n.revConvolver.buffer) return;

    // First impulse: build now so the effect is audible immediately.
    if (!n.revConvolver.buffer) {
      n.revConvolver.buffer = buildReverbImpulse(ctx, size, decay, damping);
      Engine.lastReverbKey = key;
      return;
    }

    Engine._pendingReverbKey = key;
    if (Engine._reverbTimer) clearTimeout(Engine._reverbTimer);
    Engine._reverbTimer = setTimeout(() => {
      Engine._reverbTimer = null;
      if (Engine.lastReverbKey === Engine._pendingReverbKey) return;
      if (!Engine.nodes || !Engine.nodes.revConvolver || !Engine.ctx) return;
      Engine.nodes.revConvolver.buffer = buildReverbImpulse(
        Engine.ctx,
        size,
        decay,
        damping,
      );
      Engine.lastReverbKey = Engine._pendingReverbKey;
    }, 140);
  }

  function lerp(a, b, t) {
    t = Math.max(0, Math.min(1, t));
    return a + (b - a) * t;
  }

  /**
   * Glide an AudioParam instead of jumping it. Every live noise control goes
   * through here: stepping a filter or a gain mid-playback is what produces
   * the clicks and zipper noise that make cleaning sound "broken".
   */
  function ramp(param, value, tc) {
    if (!param) return;
    const ctx = Engine.ctx;
    if (!ctx) {
      param.value = value;
      return;
    }
    try {
      param.setTargetAtTime(value, ctx.currentTime, tc || 0.05);
    } catch (_) {
      param.value = value;
    }
  }

  function noiseAmount(s) {
    if (!s || !s.noise || !s.noise.enabled) return 0;
    const red = s.noise.reduction ?? 0.78;
    let thr = s.noise.gainDb ?? -34;
    if (thr > -8) thr = -34;
    const depth = Math.min(1, Math.max(0, (-thr) / 60));
    return Math.min(1, Math.max(0.18, 0.32 + red * 0.42 + depth * 0.38));
  }

  function noiseKey(s) {
    if (!s || !s.noise) return 'off';
    const n = s.noise;
    return [
      n.enabled ? 1 : 0,
      Number(n.reduction ?? 0).toFixed(4),
      Number(n.gainDb ?? 0).toFixed(3),
      Number(n.threshold ?? 0).toFixed(3),
      Number(n.sensitivity ?? 0).toFixed(3),
      Number(n.voiceProtect ?? 0).toFixed(3),
      Number(n.wind ?? 0).toFixed(3),
      Number(n.hiss ?? 0).toFixed(3),
      Number(n.artifact ?? 0).toFixed(3),
      n.aiSmart ? 1 : 0,
    ].join(':');
  }

  /**
   * Resolve the noise-cancellation controls into the numbers the STFT pass
   * needs. In AI Smart Mode the measured noise floor and spectral tilt steer
   * the aggressive parameters so speech survives whatever the recording holds.
   */
  function noiseConfig(s) {
    const n = (s && s.noise) || {};
    const cfg = {
      reduction: clamp01(n.reduction ?? 0.72),
      threshold: clamp01(n.threshold ?? 0.45),
      sensitivity: clamp01(n.sensitivity ?? 0.55),
      voiceProtect: clamp01(n.voiceProtect ?? 0.7),
      wind: clamp01(n.wind ?? 0.35),
      hiss: clamp01(n.hiss ?? 0.4),
      artifact: clamp01(n.artifact ?? 0.6),
      aiSmart: !!n.aiSmart,
    };

    if (cfg.aiSmart && Engine.noiseProfile) {
      const p = Engine.noiseProfile;
      // Loud noise floor -> subtract harder; quiet floor -> stay gentle.
      cfg.threshold = clamp01(0.25 + p.floor * 0.6);
      cfg.sensitivity = clamp01(0.35 + p.floor * 0.7);
      // Bright, hissy recordings need more HF work; rumbly ones need wind cut.
      cfg.hiss = clamp01(0.2 + p.tilt * 0.75);
      cfg.wind = clamp01(0.15 + p.rumble * 0.8);
      // Never let automation chew the voice: protection scales with the floor.
      cfg.voiceProtect = clamp01(0.6 + p.floor * 0.3);
      cfg.artifact = clamp01(0.5 + p.floor * 0.35);
    }
    return cfg;
  }

  /**
   * Measure the noise floor from the quietest frames: overall level, spectral
   * tilt (hiss vs rumble) and low-frequency energy. Cheap, single pass.
   */
  function measureNoiseProfile(buffer) {
    if (!buffer) return null;
    const sr = buffer.sampleRate;
    const data = buffer.getChannelData(0);
    const win = Math.max(256, Math.floor(sr * 0.02));
    const frames = Math.min(1200, Math.floor(data.length / win));
    if (frames < 4) return null;

    const rms = new Float32Array(frames);
    for (let f = 0; f < frames; f++) {
      let sum = 0;
      const off = f * win;
      for (let i = 0; i < win; i += 2) {
        const v = data[off + i] || 0;
        sum += v * v;
      }
      rms[f] = Math.sqrt(sum / (win / 2));
    }

    const sorted = Float32Array.from(rms).sort();
    const quietN = Math.max(2, Math.floor(frames * 0.12));
    let floorRms = 0;
    for (let i = 0; i < quietN; i++) floorRms += sorted[i];
    floorRms /= quietN;

    let speechRms = 0;
    for (let i = frames - quietN; i < frames; i++) speechRms += sorted[i];
    speechRms /= quietN;

    // Spectral balance of the quietest region via a one-pole split.
    let lowE = 0;
    let highE = 0;
    let lp = 0;
    const quietStart = rms.indexOf(sorted[0]) * win;
    const scanLen = Math.min(data.length - quietStart, win * quietN);
    for (let i = 0; i < scanLen; i++) {
      const v = data[quietStart + i] || 0;
      lp += (v - lp) * 0.06;
      lowE += lp * lp;
      const hi = v - lp;
      highE += hi * hi;
    }
    const totalE = lowE + highE + 1e-12;

    // Map to 0..1 controls: -60dBFS floor ~ 0, -20dBFS floor ~ 1.
    const floorDb = 20 * Math.log10(Math.max(1e-7, floorRms));
    const snrDb =
      20 * Math.log10(Math.max(1e-7, speechRms)) - floorDb;

    return {
      floor: clamp01((floorDb + 60) / 40),
      tilt: clamp01(highE / totalE),
      rumble: clamp01((lowE / totalE) * 1.4),
      snr: snrDb,
    };
  }

  async function waitForDenoise(maxMs) {
    const start = Date.now();
    while (Engine.denoiseBusy || Engine.pendingDenoise) {
      if (Date.now() - start > maxMs) return false;
      await new Promise((r) => setTimeout(r, 20));
    }
    return true;
  }

  // ---- Compact radix-2 FFT (in-place, real/imag arrays) ----
  function fft(re, im, inverse) {
    const n = re.length;
    for (let i = 1, j = 0; i < n; i++) {
      let bit = n >> 1;
      for (; j & bit; bit >>= 1) j ^= bit;
      j ^= bit;
      if (i < j) {
        let tr = re[i];
        re[i] = re[j];
        re[j] = tr;
        let ti = im[i];
        im[i] = im[j];
        im[j] = ti;
      }
    }
    for (let len = 2; len <= n; len <<= 1) {
      const ang = ((inverse ? 2 : -2) * Math.PI) / len;
      const wlenRe = Math.cos(ang);
      const wlenIm = Math.sin(ang);
      for (let i = 0; i < n; i += len) {
        let wRe = 1;
        let wIm = 0;
        for (let j = 0; j < len / 2; j++) {
          const uRe = re[i + j];
          const uIm = im[i + j];
          const vRe = re[i + j + len / 2] * wRe - im[i + j + len / 2] * wIm;
          const vIm = re[i + j + len / 2] * wIm + im[i + j + len / 2] * wRe;
          re[i + j] = uRe + vRe;
          im[i + j] = uIm + vIm;
          re[i + j + len / 2] = uRe - vRe;
          im[i + j + len / 2] = uIm - vIm;
          const nextWRe = wRe * wlenRe - wIm * wlenIm;
          wIm = wRe * wlenIm + wIm * wlenRe;
          wRe = nextWRe;
        }
      }
    }
    if (inverse) {
      for (let i = 0; i < n; i++) {
        re[i] /= n;
        im[i] /= n;
      }
    }
  }

  function hann(n) {
    const w = new Float32Array(n);
    for (let i = 0; i < n; i++) {
      w[i] = 0.5 * (1 - Math.cos((2 * Math.PI * i) / (n - 1)));
    }
    return w;
  }

  /**
   * Studio spectral subtraction (sync core used by chunked async wrapper).
   */
  function spectralDenoise(audioBuffer, amount, cfg) {
    return spectralDenoiseRange(audioBuffer, amount, 0, audioBuffer.length, cfg);
  }

  function spectralDenoiseRange(audioBuffer, amount, startSample, endSample, cfg) {
    const nc = cfg || noiseConfig(Engine.settings);
    const ctx = Engine.ctx;
    const channels = audioBuffer.numberOfChannels;
    const fullLen = audioBuffer.length;
    const start = Math.max(0, startSample | 0);
    const end = Math.min(fullLen, endSample | 0);
    const length = Math.max(0, end - start);
    if (length < 64) {
      const tiny = ctx.createBuffer(channels, Math.max(1, length), audioBuffer.sampleRate);
      for (let ch = 0; ch < channels; ch++) {
        tiny.copyToChannel(audioBuffer.getChannelData(ch).subarray(start, end), ch);
      }
      return tiny;
    }

    const sampleRate = audioBuffer.sampleRate;
    const out = ctx.createBuffer(channels, length, sampleRate);

    const durationSec = length / sampleRate;
    const ultraFast = durationSec > 90 || fullLen / sampleRate > 180;
    const fastMode = durationSec > 45 || fullLen / sampleRate > 90;
    const FFT = ultraFast ? 512 : fastMode ? 1024 : 2048;
    const HOP = FFT / 2;
    const bins = FFT / 2;
    const window = hann(FFT);
    const denoiseAmount = Math.min(amount, 0.96);
    const oversub =
      lerp(1.25, fastMode ? 2.35 : 2.75, denoiseAmount) *
      lerp(0.85, 1.35, nc.threshold);
    const floor = Math.min(
      0.42,
      lerp(0.18, fastMode ? 0.08 : 0.055, denoiseAmount) *
        lerp(0.7, 1.85, nc.voiceProtect),
    );
    // Sensitivity widens the pool of frames treated as "noise only".
    const quietRatio =
      (ultraFast ? 0.06 : fastMode ? 0.1 : 0.18) * lerp(0.6, 1.9, nc.sensitivity);
    const earlySeconds = (fastMode ? 0.15 : 0.35) * lerp(0.7, 1.6, nc.sensitivity);
    // Artifact reduction = heavier smoothing of the noise curve and the gains,
    // which is what kills the "musical noise" warble.
    const smoothPasses = (fastMode ? 1 : 2) + Math.round(nc.artifact * 2);
    const gainInertia = lerp(0.55, 0.93, nc.artifact);
    // Wind / plosive control: how hard the sub-bass region is pulled down.
    const windCut = lerp(0.6, 0.06, nc.wind);
    const windFreq = lerp(70, 150, nc.wind);
    // Hiss control. Never fully removed: a completely dead top end is the
    // clearest tell that a recording has been machine-cleaned.
    const hissCut = lerp(0.92, 0.28, nc.hiss);
    // Speech band kept intact — down to 140Hz so low male fundamentals and
    // Qur'anic recitation keep their chest tone.
    const voiceLo = 140;
    const voiceHi = lerp(4200, 6500, nc.voiceProtect);
    const voiceKeep = lerp(0.35, 0.95, nc.voiceProtect);
    const processedChannels = 1; // mono process — huge win on stereo long files

    for (let ch = 0; ch < processedChannels; ch++) {
      const inputFull = audioBuffer.getChannelData(ch);
      const input = inputFull.subarray(start, end);
      const output = out.getChannelData(ch);
      const frameCount = Math.max(1, Math.floor((length - FFT) / HOP) + 1);

      const energies = new Float32Array(frameCount);
      for (let f = 0; f < frameCount; f++) {
        const off = f * HOP;
        let e = 0;
        for (let i = 0; i < FFT; i += 2) {
          const s = input[Math.min(length - 1, off + i)] || 0;
          e += s * s;
        }
        energies[f] = e / (FFT / 2);
      }

      const indexed = Array.from(energies, (e, i) => ({ e, i }));
      indexed.sort((a, b) => a.e - b.e);
      const quietN = Math.max(3, Math.floor(frameCount * quietRatio));
      const noiseMag = new Float32Array(bins + 1);
      let noiseFrames = 0;

      const earlyFrames =
        Math.min(frameCount, Math.floor((sampleRate * earlySeconds) / HOP));
      const useSet = new Set();
      for (let i = 0; i < quietN; i++) useSet.add(indexed[i].i);
      for (let i = 0; i < earlyFrames; i++) {
        if (energies[i] <= indexed[Math.min(indexed.length - 1, quietN)].e * 1.8) {
          useSet.add(i);
        }
      }

      const re = new Float32Array(FFT);
      const im = new Float32Array(FFT);

      useSet.forEach((fi) => {
        const off = fi * HOP;
        for (let i = 0; i < FFT; i++) {
          re[i] = (input[Math.min(length - 1, off + i)] || 0) * window[i];
          im[i] = 0;
        }
        fft(re, im, false);
        for (let k = 0; k <= bins; k++) {
          noiseMag[k] += Math.hypot(re[k], im[k]);
        }
        noiseFrames++;
      });

      if (noiseFrames < 1) noiseFrames = 1;
      for (let k = 0; k <= bins; k++) noiseMag[k] /= noiseFrames;
      for (let pass = 0; pass < smoothPasses; pass++) {
        const tmp = noiseMag.slice();
        for (let k = 1; k < bins; k++) {
          noiseMag[k] = 0.25 * tmp[k - 1] + 0.5 * tmp[k] + 0.25 * tmp[k + 1];
        }
      }

      const ola = new Float32Array(length);
      const norm = new Float32Array(length);
      let prevGain = new Float32Array(bins + 1);
      prevGain.fill(1);
      const gainBuf = new Float32Array(bins + 1);
      const gainTmp = new Float32Array(bins + 1);

      for (let f = 0; f < frameCount; f++) {
        const off = f * HOP;
        for (let i = 0; i < FFT; i++) {
          re[i] = (input[Math.min(length - 1, off + i)] || 0) * window[i];
          im[i] = 0;
        }
        fft(re, im, false);

        // Pass 1 — work out the gain for every bin.
        for (let k = 0; k <= bins; k++) {
          const mag = Math.hypot(re[k], im[k]);
          const noise = noiseMag[k];
          const freq = (k * sampleRate) / FFT;
          const inVoice = freq >= voiceLo && freq <= voiceHi;

          // Inside the speech band we subtract less and keep a higher floor —
          // this is what stops the "underwater / processed" character.
          const sub = inVoice ? oversub * (1 - voiceKeep * 0.55) : oversub;
          let clean = mag - sub * noise;
          const minKeep = (inVoice ? floor * lerp(1, 3.2, voiceKeep) : floor) * mag;
          if (clean < minKeep) clean = minKeep;
          let g = mag > 1e-9 ? clean / mag : 0;

          if (freq < windFreq) {
            // Wind, breath and mic pops all live below the voice fundamental.
            const depth = 1 - freq / windFreq;
            g *= lerp(1, windCut, depth * lerp(0.6, 1, amount));
          }
          if (freq > 7000) {
            g *= lerp(1, hissCut, lerp(0.35, 1, amount));
          }
          // Mains hum is left to the biquad notches: at this FFT size a bin is
          // 20Hz+ wide, so notching here would take the low vocal fundamentals
          // that sit right beside 100Hz and 120Hz along with it.

          gainBuf[k] = g;
        }

        // Smooth the gain curve across frequency — the classic cure for
        // "musical noise". Smoothing the gains never smears the signal itself,
        // which is what happens if you average the spectrum directly.
        if (nc.artifact > 0.05) {
          const w = 0.5 * nc.artifact;
          gainTmp.set(gainBuf);
          for (let k = 1; k < bins; k++) {
            gainBuf[k] =
              gainTmp[k] * (1 - w) + (gainTmp[k - 1] + gainTmp[k + 1]) * (w * 0.5);
          }
        }

        // Pass 2 — apply, with temporal inertia so gains never jump per frame.
        for (let k = 0; k <= bins; k++) {
          const g = gainInertia * prevGain[k] + (1 - gainInertia) * gainBuf[k];
          prevGain[k] = g;
          re[k] *= g;
          im[k] *= g;
          if (k > 0 && k < bins) {
            re[FFT - k] *= g;
            im[FFT - k] *= g;
          }
        }

        fft(re, im, true);
        for (let i = 0; i < FFT; i++) {
          const idx = off + i;
          if (idx >= length) break;
          ola[idx] += re[i] * window[i];
          norm[idx] += window[i] * window[i];
        }
      }

      // Straight overlap-add. There used to be a per-sample residual gate here,
      // but zeroing individual samples below a threshold also clips every zero
      // crossing of loud material, which adds crossover distortion to the whole
      // file. Anything still audible is handled in the spectral domain above.
      for (let i = 0; i < length; i++) {
        output[i] = norm[i] > 1e-8 ? ola[i] / norm[i] : 0;
      }
    }

    if (channels > 1) {
      const mono = out.getChannelData(0);
      for (let ch = 1; ch < channels; ch++) {
        out.copyToChannel(mono, ch);
      }
    }

    return out;
  }

  /**
   * Chunked denoise so large files stay responsive (yields to UI each chunk).
   */
  async function spectralDenoiseAsync(audioBuffer, amount, token, opts) {
    const forceFull = !!(opts && opts.forceFull);
    const cfg = (opts && opts.cfg) || noiseConfig(Engine.settings);
    const durationSec = audioBuffer.duration;
    // Preview on very long files: skip offline STFT (live polish still runs).
    // Export (forceFull) still processes in chunks.
    if (durationSec > 20 * 60 && !forceFull) {
      return audioBuffer;
    }

    const sampleRate = audioBuffer.sampleRate;
    const total = audioBuffer.length;
    const chunkSec =
      durationSec > 600 ? 18 : durationSec > 240 ? 28 : 45;
    const chunkSamples = Math.floor(chunkSec * sampleRate);
    const overlap = Math.floor(0.04 * sampleRate);
    const channels = audioBuffer.numberOfChannels;
    const out = Engine.ctx.createBuffer(channels, total, sampleRate);

    for (let ch = 0; ch < channels; ch++) {
      out.getChannelData(ch).set(audioBuffer.getChannelData(ch));
    }

    for (let start = 0; start < total; start += chunkSamples - overlap) {
      if (token !== Engine.denoiseToken) return null;
      const end = Math.min(total, start + chunkSamples);
      const piece = spectralDenoiseRange(audioBuffer, amount, start, end, cfg);
      const fade = Math.min(overlap, piece.length);
      for (let ch = 0; ch < channels; ch++) {
        const dst = out.getChannelData(ch);
        const src = piece.getChannelData(Math.min(ch, piece.numberOfChannels - 1));
        for (let i = 0; i < src.length; i++) {
          const gi = start + i;
          if (gi >= total) break;
          let g = 1;
          if (start > 0 && i < fade) g = i / fade;
          if (end < total && i > src.length - fade) g = (src.length - i) / fade;
          g = Math.max(0, Math.min(1, g));
          dst[gi] = dst[gi] * (1 - g) + src[i] * g;
        }
      }
      await new Promise((r) => setTimeout(r, 0));
    }
    return out;
  }

  function buildGraph() {
    const ctx = Engine.ctx;
    const input = ctx.createGain();
    input.gain.value = 1;

    const hp = ctx.createBiquadFilter();
    hp.type = 'highpass';
    hp.frequency.value = 70;
    hp.Q.value = 0.7;

    // Light realtime polish after spectral denoise
    const noiseHp = ctx.createBiquadFilter();
    noiseHp.type = 'highpass';
    noiseHp.frequency.value = 80;
    const noiseLp = ctx.createBiquadFilter();
    noiseLp.type = 'lowpass';
    noiseLp.frequency.value = 14000;
    const hissShelf = ctx.createBiquadFilter();
    hissShelf.type = 'highshelf';
    hissShelf.frequency.value = 6000;
    hissShelf.gain.value = 0;

    // Mains hum: narrow notches on 50Hz / 100Hz / 150Hz and 60Hz / 120Hz.
    // Very high Q so the voice fundamental is untouched.
    const humNotches = [50, 100, 150, 60, 120].map((f) => {
      const nf = ctx.createBiquadFilter();
      nf.type = 'notch';
      nf.frequency.value = f;
      nf.Q.value = 28;
      nf.gain.value = 0;
      nf.baseFreq = f;
      return nf;
    });

    // Wind / breath / plosives — a steeper second-order high-pass than the
    // safety `hp`, driven by the Wind Noise Reduction slider.
    const windHp = ctx.createBiquadFilter();
    windHp.type = 'highpass';
    windHp.frequency.value = 30;
    windHp.Q.value = 0.6;

    // Voice Protection: gently lifts the intelligibility band back after the
    // spectral pass, so cleaning never leaves the voice thin.
    const voiceBand = ctx.createBiquadFilter();
    voiceBand.type = 'peaking';
    voiceBand.frequency.value = 1900;
    voiceBand.Q.value = 0.7;
    voiceBand.gain.value = 0;

    const gate = ctx.createDynamicsCompressor();
    gate.threshold.value = 0;
    gate.knee.value = 8;
    gate.ratio.value = 1;
    gate.attack.value = 0.005;
    gate.release.value = 0.15;

    // Real-time soft gate: `nrDetect` listens to the cleaned signal and
    // `nrGate` ducks only the gaps between words. Capped attenuation keeps the
    // room tone alive instead of pumping in and out of dead silence.
    const nrDetect = ctx.createAnalyser();
    nrDetect.fftSize = 1024;
    nrDetect.smoothingTimeConstant = 0;
    const nrGate = ctx.createGain();
    nrGate.gain.value = 1;

    // Real-time multiband noise reduction. Four filters in series whose gains
    // are driven by side-chain detectors: rumble and hiss can be pulled down
    // hard while the two voice bands barely move. Serial dynamic EQ instead of
    // a split/sum crossover, so there is no phase cancellation to colour it.
    const nrBands = [
      { type: 'lowshelf', freq: 180 },
      { type: 'peaking', freq: 520, q: 0.85 },
      { type: 'peaking', freq: 2600, q: 0.85 },
      { type: 'highshelf', freq: 5200 },
    ].map((d) => {
      const f = ctx.createBiquadFilter();
      f.type = d.type;
      f.frequency.value = d.freq;
      if (d.q) f.Q.value = d.q;
      f.gain.value = 0;
      return f;
    });

    // Silent sink: a filter that cannot reach the destination is not guaranteed
    // to be rendered, so the detectors terminate here at zero gain.
    const detSink = ctx.createGain();
    detSink.gain.value = 0;

    const nrDetectors = [
      { type: 'lowpass', freq: 180 },
      { type: 'bandpass', freq: 520, q: 0.9 },
      { type: 'bandpass', freq: 2600, q: 0.9 },
      { type: 'highpass', freq: 5200 },
    ].map((d) => {
      const f = ctx.createBiquadFilter();
      f.type = d.type;
      f.frequency.value = d.freq;
      if (d.q) f.Q.value = d.q;
      const an = ctx.createAnalyser();
      an.fftSize = 512;
      an.smoothingTimeConstant = 0;
      f.connect(an);
      f.connect(detSink);
      return { filter: f, analyser: an };
    });

    // Sits after `master` so a buffer hot-swap can dip the output without
    // fighting the volume that applyLivePolish writes to `master`.
    const swapGain = ctx.createGain();
    swapGain.gain.value = 1;

    const nrMakeup = ctx.createGain();
    nrMakeup.gain.value = 1;

    const bassShelf = ctx.createBiquadFilter();
    bassShelf.type = 'lowshelf';
    bassShelf.frequency.value = 140;
    bassShelf.gain.value = 0;

    // Wider, gentler bells — musical instead of peaky (console-style EQ).
    const lowMid = ctx.createBiquadFilter();
    lowMid.type = 'peaking';
    lowMid.frequency.value = 320;
    lowMid.Q.value = 0.9;
    lowMid.gain.value = 0;

    const presence = ctx.createBiquadFilter();
    presence.type = 'peaking';
    presence.frequency.value = 3200;
    presence.Q.value = 0.85;
    presence.gain.value = 0;

    // True "air" band — 10.5kHz shelf adds sheen without harshness at 6-8kHz.
    const air = ctx.createBiquadFilter();
    air.type = 'highshelf';
    air.frequency.value = 10500;
    air.gain.value = 0;

    const comp = ctx.createDynamicsCompressor();
    comp.threshold.value = -22;
    comp.knee.value = 18;
    comp.ratio.value = 2.5;
    comp.attack.value = 0.02;
    comp.release.value = 0.22;

    const echoInput = ctx.createGain();
    const echoDelay1 = ctx.createDelay(2.0);
    const echoDelay2 = ctx.createDelay(2.0);
    const echoTone = ctx.createBiquadFilter();
    echoTone.type = 'lowpass';
    echoTone.frequency.value = 5200;
    const echoFeedback = ctx.createGain();
    echoFeedback.gain.value = 0;
    const echoWet1 = ctx.createGain();
    echoWet1.gain.value = 0;
    const echoWet2 = ctx.createGain();
    echoWet2.gain.value = 0;
    const echoWet = ctx.createGain();
    echoWet.gain.value = 1;

    echoInput.connect(echoDelay1);
    echoDelay1.connect(echoTone);
    echoTone.connect(echoWet1);
    echoTone.connect(echoFeedback);
    echoFeedback.connect(echoDelay1);
    echoFeedback.connect(echoDelay2);
    echoDelay2.connect(echoWet2);
    echoWet1.connect(echoWet);
    echoWet2.connect(echoWet);

    const revInput = ctx.createGain();
    const revPreDelay = ctx.createDelay(0.5);
    revPreDelay.delayTime.value = 0.02;
    const revPreHp = ctx.createBiquadFilter();
    revPreHp.type = 'highpass';
    revPreHp.frequency.value = 130;
    const revPreLp = ctx.createBiquadFilter();
    revPreLp.type = 'lowpass';
    revPreLp.frequency.value = 7800;
    const revConvolver = ctx.createConvolver();
    revConvolver.normalize = true;
    const revPostHp = ctx.createBiquadFilter();
    revPostHp.type = 'highpass';
    revPostHp.frequency.value = 110;
    revPostHp.Q.value = 0.7;
    // Cut reverb mud around 300Hz so the tail never masks the voice.
    const revPostDip = ctx.createBiquadFilter();
    revPostDip.type = 'peaking';
    revPostDip.frequency.value = 310;
    revPostDip.Q.value = 0.85;
    revPostDip.gain.value = 0;
    const revPostLp = ctx.createBiquadFilter();
    revPostLp.type = 'lowpass';
    revPostLp.frequency.value = 7200;
    const revWet = ctx.createGain();
    revWet.gain.value = 0;
    const revEarly = [0.012, 0.019, 0.031, 0.047].map((t) => {
      const d = ctx.createDelay(0.35);
      d.delayTime.value = t;
      const g = ctx.createGain();
      g.gain.value = 0;
      revInput.connect(d);
      d.connect(g);
      g.connect(revWet);
      return { delay: d, gain: g };
    });

    revInput.connect(revPreDelay);
    revPreDelay.connect(revPreHp);
    revPreHp.connect(revPreLp);
    revPreLp.connect(revConvolver);
    revConvolver.connect(revPostHp);
    revPostHp.connect(revPostDip);
    revPostDip.connect(revPostLp);
    revPostLp.connect(revWet);

    const dry = ctx.createGain();
    dry.gain.value = 1;
    const master = ctx.createGain();
    master.gain.value = 1;
    const pan = ctx.createStereoPanner ? ctx.createStereoPanner() : null;

    let nrChain = input.connect(hp).connect(windHp).connect(noiseHp);
    for (const nf of humNotches) nrChain = nrChain.connect(nf);
    let dynChain = nrChain
      .connect(noiseLp)
      .connect(hissShelf)
      .connect(voiceBand);
    for (const band of nrBands) dynChain = dynChain.connect(band);
    dynChain
      .connect(gate)
      .connect(nrGate)
      .connect(nrMakeup)
      .connect(bassShelf)
      .connect(lowMid)
      .connect(presence)
      .connect(air)
      .connect(comp);

    // Detector taps sit before the dynamics so they read the real level, not
    // the already-ducked one (a feedback loop would make the gate chatter).
    voiceBand.connect(nrDetect);
    for (const d of nrDetectors) voiceBand.connect(d.filter);

    comp.connect(dry);
    comp.connect(echoInput);
    comp.connect(revInput);
    dry.connect(master);
    echoWet.connect(master);
    revWet.connect(master);

    // Live level meters (tap — does not color the sound).
    const analyser = ctx.createAnalyser();
    analyser.fftSize = 2048;
    analyser.smoothingTimeConstant = 0;

    master.connect(swapGain);
    detSink.connect(ctx.destination);
    if (pan) {
      swapGain.connect(pan);
      pan.connect(ctx.destination);
      pan.connect(analyser);
    } else {
      swapGain.connect(ctx.destination);
      swapGain.connect(analyser);
    }

    Engine.nodes = {
      input,
      hp,
      noiseHp,
      noiseLp,
      hissShelf,
      humNotches,
      windHp,
      voiceBand,
      gate,
      nrDetect,
      nrGate,
      nrBands,
      nrDetectors,
      swapGain,
      nrMakeup,
      bassShelf,
      lowMid,
      presence,
      air,
      comp,
      echoInput,
      echoDelay1,
      echoDelay2,
      echoTone,
      echoFeedback,
      echoWet1,
      echoWet2,
      echoWet,
      revInput,
      revPreDelay,
      revPreHp,
      revPreLp,
      revConvolver,
      revPostHp,
      revPostDip,
      revPostLp,
      revWet,
      revEarly,
      dry,
      master,
      pan,
      analyser,
    };
    Engine._meterBuf = new Uint8Array(analyser.fftSize);
    Engine._envL = 0;
    Engine._envR = 0;
  }

  /** Instant peak+rms from analyser time domain (what you hear). */
  function analyserInstant(analyser, buf) {
    if (!analyser || !buf) return 0;
    analyser.getByteTimeDomainData(buf);
    let sum = 0;
    let peak = 0;
    for (let i = 0; i < buf.length; i++) {
      const v = Math.abs((buf[i] - 128) / 128);
      sum += v * v;
      if (v > peak) peak = v;
    }
    const rms = Math.sqrt(sum / buf.length);
    return Math.min(1, peak * 0.92 + rms * 1.15);
  }

  /**
   * Exact amplitude from the playing AudioBuffer around the playhead.
   * This tracks speech/music punch 1:1 with the audible waveform.
   */
  function bufferInstant() {
    const buf = Engine.buffer || Engine.originalBuffer;
    if (!buf) return { l: 0, r: 0 };
    const t = currentPosition();
    const sr = buf.sampleRate;
    const i0 = Math.max(0, Math.floor(t * sr));
    // ~14ms window — fine enough to follow syllables continuously.
    const win = Math.max(32, Math.floor(sr * 0.014));
    const ch0 = buf.getChannelData(0);
    const ch1 = buf.numberOfChannels > 1 ? buf.getChannelData(1) : ch0;
    const end = Math.min(ch0.length, i0 + win);
    if (i0 >= ch0.length) return { l: 0, r: 0 };

    let peakL = 0;
    let peakR = 0;
    let sumL = 0;
    let sumR = 0;
    let n = 0;
    for (let i = i0; i < end; i++) {
      const a = Math.abs(ch0[i]);
      const b = Math.abs(ch1[i]);
      if (a > peakL) peakL = a;
      if (b > peakR) peakR = b;
      sumL += a * a;
      sumR += b * b;
      n++;
    }
    if (n === 0) return { l: 0, r: 0 };
    const rmsL = Math.sqrt(sumL / n);
    const rmsR = Math.sqrt(sumR / n);
    // Map float PCM to lively 0..1 VU (speech often sits lower).
    const l = Math.min(1, peakL * 1.35 + rmsL * 2.1);
    const r = Math.min(1, peakR * 1.35 + rmsR * 2.1);
    return { l, r };
  }

  function meterBallistics(prev, next) {
    // Professional VU: punchy attack, readable release.
    if (next >= prev) return prev + (next - prev) * 0.88;
    return prev + (next - prev) * 0.28;
  }

  function meterEnvelope(prev, next) {
    return meterBallistics(prev, next);
  }

  /**
   * Real-time soft noise gate. Follows the signal envelope and pulls down only
   * what sits below the Threshold, by at most a dozen dB. A hard gate is what
   * makes speech sound chopped and unnatural, so this one never closes fully
   * and always releases slowly.
   */
  function startNrGate() {
    if (Engine._nrGateRaf) return;
    const wide = new Float32Array(1024);
    const band = new Float32Array(512);
    let env = 0;
    let last = 0;
    let warmup = 0;
    const bandEnv = [0, 0, 0, 0];
    const bandFloor = [0, 0, 0, 0];
    const bandCut = [0, 0, 0, 0];

    const rmsOf = (arr) => {
      let sum = 0;
      for (let i = 0; i < arr.length; i++) sum += arr[i] * arr[i];
      return Math.sqrt(sum / arr.length);
    };

    const openUp = (n) => {
      ramp(n.nrGate.gain, 1, 0.1);
      if (n.nrBands) for (const b of n.nrBands) ramp(b.gain, 0, 0.1);
    };

    const tick = () => {
      Engine._nrGateRaf = requestAnimationFrame(tick);
      const n = Engine.nodes;
      const s = Engine.settings;
      if (!n || !n.nrDetect || !n.nrGate) return;

      const now = performance.now();
      const dt = last ? now - last : 16;
      last = now;

      const on = !!(s && s.noise && s.noise.enabled) && Engine.playing;
      // Backgrounded tab: rAF stalls, so open up rather than freeze a duck.
      if (!on || dt > 250) {
        env = 0;
        warmup = 0;
        for (let i = 0; i < 4; i++) {
          bandEnv[i] = 0;
          bandFloor[i] = 0;
          bandCut[i] = 0;
        }
        openUp(n);
        if (!on) {
          cancelAnimationFrame(Engine._nrGateRaf);
          Engine._nrGateRaf = null;
        }
        return;
      }

      const nc = noiseConfig(s);
      const red = Math.min(1, noiseAmount(s));
      const prot = nc.voiceProtect;

      // ---- Broadband gate: a gentle overall duck in the gaps ----
      n.nrDetect.getFloatTimeDomainData(wide);
      const rms = rmsOf(wide);
      env = rms > env ? rms * 0.6 + env * 0.4 : env * lerp(0.9, 0.985, nc.artifact);
      const db = 20 * Math.log10(Math.max(1e-7, env));
      const thrDb = lerp(-64, -40, nc.threshold);
      const wideMax = lerp(2, 7, nc.sensitivity) * red;
      const knee = lerp(16, 6, nc.sensitivity);
      let cut = 0;
      if (db < thrDb) cut = Math.min(wideMax, ((thrDb - db) / knee) * wideMax);
      ramp(
        n.nrGate.gain,
        Math.pow(10, -cut / 20),
        cut > 0 ? lerp(0.03, 0.09, nc.artifact) : 0.008,
      );

      // ---- Multiband: how far each band may be pulled down ----
      if (!n.nrDetectors || !n.nrBands) return;
      const maxCut = [
        lerp(0, 24, red) * (0.35 + nc.wind * 0.65),
        lerp(0, 9, red) * (1 - prot * 0.75),
        lerp(0, 8, red) * (1 - prot * 0.7),
        lerp(0, 26, red) * (0.35 + nc.hiss * 0.65),
      ];
      // SNR above the tracked floor at which a band counts as "signal".
      const snrThr = lerp(3, 14, nc.threshold);
      const snrKnee = lerp(14, 5, nc.sensitivity);
      // Opening has to be quick or word onsets get clipped; closing has to be
      // slow or the result pumps. Artifact reduction lengthens the close.
      const closeTc = lerp(0.07, 0.24, nc.artifact);

      if (warmup < 12) warmup++;

      for (let i = 0; i < n.nrBands.length; i++) {
        const det = n.nrDetectors[i];
        if (!det) continue;
        det.analyser.getFloatTimeDomainData(band);
        const bRms = rmsOf(band);

        bandEnv[i] =
          bRms > bandEnv[i]
            ? bRms * 0.55 + bandEnv[i] * 0.45
            : bandEnv[i] * 0.85 + bRms * 0.15;

        // Noise floor tracker: drops quickly to a new minimum, creeps back up
        // slowly (~0.8dB/s) so it follows a floor that rises mid-recording.
        if (bandFloor[i] <= 0) bandFloor[i] = bandEnv[i];
        else if (bandEnv[i] < bandFloor[i]) {
          bandFloor[i] = bandFloor[i] * 0.7 + bandEnv[i] * 0.3;
        } else {
          bandFloor[i] = bandFloor[i] * 1.0015 + 1e-9;
        }

        let want = 0;
        // Below -100dBFS there is nothing to clean, and ducking digital silence
        // would only mean the gate reopens late on the next word.
        if (warmup >= 12 && bandEnv[i] > 1e-5) {
          const snr =
            20 *
            Math.log10(
              Math.max(1e-7, bandEnv[i]) / Math.max(1e-7, bandFloor[i]),
            );
          const t = clamp01((snrThr - snr) / snrKnee);
          want = maxCut[i] * t;
        }

        const tc = want > bandCut[i] ? closeTc : 0.008;
        bandCut[i] = want;
        ramp(n.nrBands[i].gain, -want, tc);
      }
    };

    Engine._nrGateRaf = requestAnimationFrame(tick);
  }

  function stopNrGate() {
    if (Engine._nrGateRaf) {
      cancelAnimationFrame(Engine._nrGateRaf);
      Engine._nrGateRaf = null;
    }
    const n = Engine.nodes;
    if (!n) return;
    if (n.nrGate) ramp(n.nrGate.gain, 1, 0.05);
    if (n.nrBands) for (const b of n.nrBands) ramp(b.gain, 0, 0.05);
  }

  function applyLivePolish(s) {
    const n = Engine.nodes;
    if (!n || !s) return;
    const amount = noiseAmount(s);
    const nc = noiseConfig(s);
    const nOn = !!(s.noise && s.noise.enabled);

    // The deep spectral clean lives in Engine.buffer. When it is genuinely
    // baked in we only need a light touch live, otherwise the live chain
    // carries the whole job — that is what makes the sliders audible the
    // instant you move them instead of only after the offline pass finishes.
    const baked =
      !Engine.streaming &&
      Engine.denoiseReady &&
      !Engine.pendingDenoise &&
      !Engine.denoiseBusy &&
      !!Engine.buffer &&
      Engine.buffer !== Engine.originalBuffer;
    const liveAmount = nOn ? (baked ? amount * 0.55 : amount) : 0;

    if (liveAmount > 0) {
      // Only trim outside the band the voice actually lives in. Squeezing the
      // voice band itself is what makes cleaning sound thin and "processed".
      const prot = nc.voiceProtect;
      ramp(n.noiseHp.frequency, lerp(72, lerp(118, 84, prot), liveAmount));
      ramp(n.noiseLp.frequency, lerp(17500, lerp(10000, 15500, prot), liveAmount));
      ramp(n.hissShelf.frequency, lerp(6200, 9000, prot));
      ramp(n.hissShelf.gain, -lerp(0, lerp(6, 2, prot), liveAmount * nc.hiss));
      // Small presence restore for what the cleaning took away — never enough
      // to colour the voice.
      ramp(n.voiceBand.gain, lerp(0, 1.4, prot * liveAmount));
      ramp(n.nrMakeup.gain, lerp(1, 1.07, liveAmount));
    } else {
      ramp(n.noiseHp.frequency, 70);
      ramp(n.noiseLp.frequency, 18000);
      ramp(n.hissShelf.gain, 0);
      ramp(n.voiceBand.gain, 0);
      ramp(n.nrMakeup.gain, 1);
    }

    // The `gate` node is a DynamicsCompressor, so any ratio above 1 compresses
    // the voice rather than the silence between words. Held at unity: gating is
    // handled by the envelope follower below, which only touches the gaps.
    n.gate.threshold.value = 0;
    n.gate.ratio.value = 1;
    n.gate.attack.value = 0.005;
    n.gate.release.value = 0.15;

    // Wind / rumble and mains hum stay active whenever the module is on: they
    // are surgical and artifact-free, so there is no reason to hold them back.
    ramp(n.windHp.frequency, nOn ? lerp(30, 140, nc.wind) : 25, 0.08);
    n.windHp.Q.value = nOn ? lerp(0.6, 0.9, nc.wind) : 0.6;
    if (n.humNotches) {
      // Notches stay narrow at every setting — widening them would eat the low
      // male vocal fundamentals that sit right next to 100Hz and 120Hz.
      // Bypass by parking the notch at 4Hz rather than widening it.
      const humOn = nOn && nc.hiss > 0.3;
      for (const nf of n.humNotches) {
        ramp(nf.frequency, humOn ? nf.baseFreq : 4, 0.08);
        nf.Q.value = 34;
      }
    }
    if (nOn && Engine.playing) startNrGate();

    if (s.bass && s.bass.enabled) {
      const drive = Math.max(-18, Math.min(18, s.bass.gainDb ?? 0));
      n.bassShelf.frequency.value = lerp(60, 200, s.bass.bassFreq ?? 0.35);
      n.bassShelf.gain.value = Math.max(
        -18,
        Math.min(18, lerp(-8, 10, s.bass.bass ?? 0.6) + drive * 0.9),
      );
      n.lowMid.gain.value = Math.max(
        -12,
        Math.min(12, lerp(-6, 6, s.bass.lowMid ?? 0.5) + drive * 0.35),
      );
    } else {
      n.bassShelf.gain.value = 0;
      n.lowMid.gain.value = 0;
    }

    if (s.treble && s.treble.enabled) {
      const drive = Math.max(-18, Math.min(18, s.treble.gainDb ?? 0));
      n.presence.gain.value = Math.max(
        -14,
        Math.min(14, lerp(-5, 8, s.treble.highMid ?? 0.5) + drive * 0.45),
      );
      n.air.gain.value = Math.max(
        -16,
        Math.min(16, lerp(-6, 7, s.treble.brilliance ?? 0.45) + drive * 0.85),
      );
    } else {
      n.presence.gain.value = 0;
      n.air.gain.value = 0;
    }

    let echoDryDuck = 1;
    if (s.echo && s.echo.enabled) {
      const time = s.echo.time ?? 0.55;
      const fb = s.echo.feedback ?? 0.55;
      const level = s.echo.level ?? 0.65;
      const send = dbToLin(s.echo.gainDb ?? 0);
      const delaySec = lerp(0.18, 0.95, time);
      n.echoDelay1.delayTime.value = delaySec;
      n.echoDelay2.delayTime.value = delaySec * 1.52;
      n.echoFeedback.gain.value = lerp(0.28, 0.78, fb);
      const wet = lerp(0.45, 1.15, level) * send;
      n.echoWet1.gain.value = wet;
      n.echoWet2.gain.value = wet * 0.72;
      n.echoTone.frequency.value = lerp(7000, 2800, fb);
      echoDryDuck = lerp(0.92, 0.45, Math.min(1, level * Math.min(2.5, Math.max(0.05, send))));
    } else {
      n.echoFeedback.gain.value = 0;
      n.echoWet1.gain.value = 0;
      n.echoWet2.gain.value = 0;
    }

    let revDryDuck = 1;
    if (s.reverb && s.reverb.enabled) {
      const size = clamp01(s.reverb.size ?? 0.4);
      const mix = clamp01(s.reverb.mix ?? 0.25);
      const decay = clamp01(s.reverb.decay ?? 0.45);
      const send = Math.max(0.05, Math.min(3.0, dbToLin(s.reverb.gainDb ?? 0)));

      // Damping mostly follows decay; big rooms stay a bit brighter (halls).
      const damping = clamp01(decay * 0.6 + (1 - size) * 0.25 + 0.1);
      ensureLiveReverbImpulse(size, decay, damping);

      n.revPreDelay.delayTime.value = lerp(0.004, 0.085, size);
      n.revPreHp.frequency.value = lerp(100, 190, size * 0.6);
      n.revPreLp.frequency.value = lerp(11500, 4200, damping);
      n.revPostHp.frequency.value = lerp(80, 160, size * 0.6);
      n.revPostLp.frequency.value = lerp(10500, 3000, damping);
      // Deeper mud cut as mix rises — keeps the voice clear inside the tail.
      n.revPostDip.gain.value = lerp(-2, -5.5, mix);

      const earlyBase = [0.011, 0.017, 0.029, 0.043];
      const earlyWeight = [1.0, 0.84, 0.69, 0.55];
      const earlyGain =
        lerp(0.14, 0.6, mix) * lerp(0.9, 1.3, size) * Math.min(2.0, send);
      n.revEarly.forEach((tap, i) => {
        tap.delay.delayTime.value = earlyBase[i] * lerp(0.8, 2.6, size);
        tap.gain.gain.value = earlyGain * earlyWeight[i];
      });

      const wet =
        lerp(0.14, 1.9, Math.pow(mix, 0.85)) *
        lerp(0.88, 1.3, size) *
        Math.min(2.8, send);
      n.revWet.gain.value = wet;
      revDryDuck = lerp(
        1.0,
        0.28,
        Math.min(1, mix * Math.min(2.4, Math.max(0.1, send))),
      );
    } else {
      n.revWet.gain.value = 0;
      n.revEarly.forEach((tap) => {
        tap.gain.gain.value = 0;
      });
    }

    n.dry.gain.value = Math.min(echoDryDuck, revDryDuck);

    const m = s.master || {};
    n.master.gain.value = Math.max(0, Math.min(1.5, m.volume ?? 1));
    n.comp.threshold.value = lerp(-12, -28, m.compression ?? 0.35);
    n.comp.ratio.value = lerp(1.4, 6, m.compression ?? 0.35);
    n.comp.knee.value = lerp(20, 8, m.compression ?? 0.35);
    if (n.pan) n.pan.pan.value = Math.max(-1, Math.min(1, m.pan ?? 0));
  }

  /**
   * Create a BufferSource wired for the current loop flag. With `.loop = true`
   * the node never fires `onended` until stop(), which is exactly what we want.
   */
  function attachBufferSource(buf, offsetSec) {
    const ctx = Engine.ctx;
    const src = ctx.createBufferSource();
    src.buffer = buf;
    src.loop = !!Engine.loop;
    src.connect(Engine.nodes.input);
    src.onended = () => {
      if (!Engine.playing || Engine.source !== src) return;
      // Non-loop end of file.
      Engine.playing = false;
      Engine.offsetSec = 0;
      Engine.source = null;
      stopNrGate();
    };
    const offset = Math.min(
      Math.max(0, offsetSec || 0),
      Math.max(0, buf.duration - 0.01),
    );
    src.start(0, offset);
    Engine.source = src;
    Engine.offsetSec = offset;
    Engine.startCtxTime = ctx.currentTime;
    return src;
  }

  /** All FX off, master volume kept — used by the hold-to-compare dry button. */
  function applyDryPolish() {
    if (!Engine.settings) {
      applyLivePolish({
        noise: { enabled: false },
        bass: { enabled: false },
        treble: { enabled: false },
        echo: { enabled: false },
        reverb: { enabled: false },
        master: { volume: 1, pan: 0, compression: 0 },
      });
      return;
    }
    const m = Engine.settings.master || {};
    applyLivePolish({
      noise: { enabled: false },
      bass: { enabled: false },
      treble: { enabled: false },
      echo: { enabled: false },
      reverb: { enabled: false },
      master: {
        volume: m.volume ?? 1,
        pan: m.pan ?? 0,
        // No compression while comparing to the untouched original.
        compression: 0,
      },
    });
  }

  /**
   * Splice the freshly denoised buffer into playback without stopping. The old
   * and new sources are both scheduled on the audio clock, so the join is
   * sample-accurate; a short dip on `swapGain` hides the discontinuity.
   */
  function hotSwapBuffer() {
    const ctx = Engine.ctx;
    const n = Engine.nodes;
    const buf = Engine.buffer;
    if (!ctx || !n || !buf || !Engine.playing || Engine.streaming) return false;
    if (!Engine.source) return false;

    const lead = 0.09;
    const t0 = ctx.currentTime + lead;
    const pos = currentPosition() + lead;
    if (pos >= buf.duration - 0.05) return false;

    const g = n.swapGain.gain;
    try {
      g.cancelScheduledValues(ctx.currentTime);
      g.setValueAtTime(g.value, ctx.currentTime);
      g.linearRampToValueAtTime(0, t0 - 0.006);
      g.setValueAtTime(0, t0 + 0.006);
      g.linearRampToValueAtTime(1, t0 + 0.05);
    } catch (_) {}

    const old = Engine.source;
    try {
      old.onended = null;
      old.stop(t0);
    } catch (_) {}

    const src = ctx.createBufferSource();
    src.buffer = buf;
    src.loop = !!Engine.loop;
    src.connect(n.input);
    src.onended = () => {
      if (!Engine.playing || Engine.source !== src) return;
      Engine.playing = false;
      Engine.offsetSec = 0;
      Engine.source = null;
      stopNrGate();
    };
    try {
      src.start(t0, pos);
    } catch (_) {
      return false;
    }

    Engine.source = src;
    Engine.offsetSec = pos;
    Engine.startCtxTime = t0;
    setTimeout(() => {
      try {
        old.disconnect();
      } catch (_) {}
    }, 300);
    return true;
  }

  function stopSourceKeepOffset() {
    if (Engine.source) {
      try {
        Engine.source.onended = null;
        Engine.source.stop();
      } catch (_) {}
      Engine.source.disconnect();
      Engine.source = null;
    }
  }

  function clearMediaElement() {
    if (Engine.mediaEl) {
      try {
        Engine.mediaEl.pause();
        Engine.mediaEl.removeAttribute('src');
        Engine.mediaEl.load();
        if (Engine.mediaEl.parentNode) {
          Engine.mediaEl.parentNode.removeChild(Engine.mediaEl);
        }
      } catch (_) {}
    }
    if (Engine.mediaSource) {
      try {
        Engine.mediaSource.disconnect();
      } catch (_) {}
    }
    if (Engine.mediaUrl) {
      try {
        URL.revokeObjectURL(Engine.mediaUrl);
      } catch (_) {}
    }
    if (Engine._silenceTimer) {
      clearInterval(Engine._silenceTimer);
      Engine._silenceTimer = null;
    }
    Engine.mediaEl = null;
    Engine.mediaSource = null;
    Engine.mediaUrl = null;
    Engine.sourceFile = null;
    Engine.streaming = false;
    Engine.graphBypassed = false;
  }

  /** Try to decode a kept File into originalBuffer (audio-only from video works in Chrome). */
  async function tryDecodeSourceFile(maxBytes) {
    const file = Engine.sourceFile;
    if (!file || file.size >= maxBytes) return false;
    const ctx = ensureCtx();
    if (ctx.state === 'suspended') await ctx.resume();
    const ab = await file.arrayBuffer();
    const copy = ab.slice(0);
    Engine.originalBuffer = await ctx.decodeAudioData(copy);
    Engine.buffer = Engine.originalBuffer;
    Engine.streaming = false;
    Engine.denoiseReady = true;
    Engine.envelope = buildEnvelopeFast(Engine.originalBuffer);
    Engine.envelopeDuration = Engine.originalBuffer.duration;
    return true;
  }

  /** Mute/unmute speakers without touching the recorded signal. */
  function setMonitorMuted(muted) {
    const n = Engine.nodes;
    if (!n || !Engine.ctx) return;
    const outNode = n.pan || n.master;
    if (!outNode) return;
    try {
      if (muted) {
        outNode.disconnect(Engine.ctx.destination);
      } else {
        outNode.connect(Engine.ctx.destination);
      }
    } catch (_) {}
  }

  function setExportProgress(stage, value) {
    Engine.exportStage = stage || '';
    Engine.exportProgress = Math.max(0, Math.min(1, value || 0));
  }

  /**
   * Record live FX graph output while media element plays (for huge/streaming files).
   * Realtime by necessity — capture speed must stay 1×.
   */
  async function recordStreamingAudio() {
    const ctx = ensureCtx();
    if (ctx.state === 'suspended') await ctx.resume();
    if (!Engine.nodes || !Engine.nodes.master) {
      throw new Error('هیچ دەنگێک بۆ خەزنکردن نییە');
    }

    // Prefer existing element; otherwise rebuild from kept File (MP4 audio track).
    let el = Engine.mediaEl;
    let tempSource = null;
    let tempUrl = null;
    if (!el) {
      if (!Engine.sourceFile) {
        throw new Error('هیچ دەنگێک بۆ خەزنکردن نییە');
      }
      tempUrl = URL.createObjectURL(Engine.sourceFile);
      el = createMediaEl(Engine.sourceFile);
      el.src = tempUrl;
      await waitForMediaReady(
        el,
        25000,
        'نەتوانرا دەنگی ڤیدیۆ بۆ خەزنکردن باربکرێت',
      );
      tempSource = ctx.createMediaElementSource(el);
      tempSource.connect(Engine.nodes.input);
    }

    const dest = ctx.createMediaStreamDestination();
    Engine.nodes.master.connect(dest);

    const mimeCandidates = [
      'audio/webm;codecs=opus',
      'audio/webm',
      'audio/mp4',
    ];
    let mime = '';
    for (let i = 0; i < mimeCandidates.length; i++) {
      if (
        window.MediaRecorder &&
        MediaRecorder.isTypeSupported(mimeCandidates[i])
      ) {
        mime = mimeCandidates[i];
        break;
      }
    }
    if (!mime) {
      try {
        Engine.nodes.master.disconnect(dest);
      } catch (_) {}
      throw new Error(
        'ئەم وێبگەڕە پشتگیری خەزنکردنی فایلی گەورە ناکات. لە ئەپی ویندۆز/ئەندرۆید خەزنی بکە.',
      );
    }

    const chunks = [];
    const rec = new MediaRecorder(dest.stream, {
      mimeType: mime,
      audioBitsPerSecond: 192000,
    });
    rec.ondataavailable = function (e) {
      if (e.data && e.data.size > 0) chunks.push(e.data);
    };

    const stopped = new Promise(function (resolve, reject) {
      rec.onstop = resolve;
      rec.onerror = function () {
        reject(new Error('هەڵە لە تۆمارکردنی دەنگ'));
      };
    });

    const restoreAt = Engine.mediaEl ? Engine.mediaEl.currentTime || 0 : 0;
    let progressTimer = null;
    try {
      el.pause();
      el.currentTime = 0;
      await new Promise(function (r) {
        const done = function () {
          el.removeEventListener('seeked', done);
          r();
        };
        el.addEventListener('seeked', done);
        setTimeout(r, 300);
      });

      // Capture must stay at 1× — any other rate speeds up the saved audio.
      el.playbackRate = 1;
      // Silence speakers during capture (recording still gets full signal).
      setMonitorMuted(true);

      rec.start(400);
      Engine.playing = true;
      try {
        await el.play();
      } catch (playErr) {
        // Last resort: brief mute unlock then unmute (autoplay policies).
        el.muted = true;
        await el.play();
        el.muted = false;
      }

      const totalDur = Number.isFinite(el.duration) ? el.duration : 120;
      progressTimer = setInterval(function () {
        setExportProgress('record', (el.currentTime || 0) / (totalDur || 1));
      }, 250);

      await new Promise(function (resolve) {
        let settled = false;
        const finish = function () {
          if (settled) return;
          settled = true;
          el.removeEventListener('ended', finish);
          resolve();
        };
        el.addEventListener('ended', finish);
        setTimeout(finish, Math.min(totalDur * 1000 + 4000, 45 * 60 * 1000));
      });

      if (rec.state === 'recording') rec.stop();
      await stopped;
    } finally {
      if (progressTimer) clearInterval(progressTimer);
      setMonitorMuted(false);
      try {
        Engine.nodes.master.disconnect(dest);
      } catch (_) {}
      try {
        el.pause();
        el.playbackRate = 1;
      } catch (_) {}
      if (tempSource) {
        try {
          tempSource.disconnect();
        } catch (_) {}
      }
      if (tempUrl) {
        try {
          URL.revokeObjectURL(tempUrl);
        } catch (_) {}
      }
      if (tempSource && el && el !== Engine.mediaEl && el.parentNode) {
        try {
          el.parentNode.removeChild(el);
        } catch (_) {}
      }
      if (Engine.mediaEl) {
        try {
          Engine.mediaEl.currentTime = restoreAt;
          Engine.mediaEl.playbackRate = 1;
        } catch (_) {}
      }
      Engine.playing = false;
      Engine.offsetSec = restoreAt;
    }

    if (!chunks.length) {
      throw new Error('هیچ دەنگێک تۆمار نەکرا بۆ خەزنکردن');
    }

    const blob = new Blob(chunks, { type: mime.split(';')[0] });
    const ab = await blob.arrayBuffer();
    const ext = mime.indexOf('mp4') >= 0 ? '.m4a' : '.webm';
    return {
      bytes: new Uint8Array(ab),
      mime: blob.type || mime,
      ext: ext,
    };
  }

  function placeholderPeaks() {
    return new Array(64).fill(0);
  }

  function placeholderEnvelope(durationSec) {
    const n = Math.min(360, Math.max(48, Math.floor((durationSec || 60) / 2)));
    const env = new Array(n);
    for (let i = 0; i < n; i++) {
      env[i] = 0.12 + 0.08 * Math.sin((i / n) * Math.PI * 4);
    }
    return env;
  }

  function currentPosition() {
    if (Engine.streaming && Engine.mediaEl) {
      return Engine.mediaEl.currentTime || 0;
    }
    if (!Engine.playing || !Engine.ctx) return Engine.offsetSec;
    const pos = Engine.offsetSec + (Engine.ctx.currentTime - Engine.startCtxTime);
    const dur = Engine.buffer ? Engine.buffer.duration : 0;
    return Math.max(0, Math.min(dur, pos));
  }

  function peaksFromBuffer(buffer, bars) {
    return peaksFromBufferFast(buffer, bars);
  }

  /** True peak envelope — silence stays empty, loud peaks stay tall. */
  function peaksFromBufferFast(buffer, bars) {
    const ch = buffer.getChannelData(0);
    const n = ch.length;
    const ideal = Math.max(400, Math.floor(n / 32));
    bars = Math.min(Math.max(bars || ideal, 400), Math.min(ideal, 28000));
    const peaks = new Array(bars);
    let peakOfPeaks = 0;
    for (let i = 0; i < bars; i++) {
      const start = Math.floor((i / bars) * n);
      const end = Math.max(start + 1, Math.floor(((i + 1) / bars) * n));
      const span = end - start;
      const step = span > 4096 ? Math.floor(span / 2048) : 1;
      let max = 0;
      for (let j = start; j < end; j += step) {
        const v = Math.abs(ch[j]);
        if (v > max) max = v;
      }
      const v = max < 0.006 ? 0 : Math.min(1, max);
      peaks[i] = v;
      if (v > peakOfPeaks) peakOfPeaks = v;
    }
    if (peakOfPeaks > 0.02) {
      const gain = 0.97 / peakOfPeaks;
      for (let i = 0; i < bars; i++) peaks[i] = Math.min(1, peaks[i] * gain);
    }
    return peaks;
  }

  /**
   * Fast amplitude envelope (capped bins) — load must stay < ~30ms after decode.
   */
  function buildEnvelope(buffer, hopSec) {
    return buildEnvelopeFast(buffer);
  }

  function buildEnvelopeFast(buffer) {
    const durationSec = buffer.duration || buffer.length / buffer.sampleRate;
    const maxBins =
      durationSec > 600 ? 400 : durationSec > 180 ? 600 : 800;
    const ch = buffer.getChannelData(0);
    const n = ch.length;
    const env = new Array(maxBins);
    for (let i = 0; i < maxBins; i++) {
      const start = Math.floor((i / maxBins) * n);
      const end = Math.max(start + 1, Math.floor(((i + 1) / maxBins) * n));
      const step = Math.max(1, Math.floor((end - start) / 14));
      let peak = 0;
      let sum = 0;
      let c = 0;
      for (let j = start; j < end; j += step) {
        const v = Math.abs(ch[j]);
        if (v > peak) peak = v;
        sum += v * v;
        c++;
      }
      const rms = Math.sqrt(sum / Math.max(1, c));
      env[i] = Math.min(1, Math.pow(Math.max(0, peak * 0.65 + rms * 1.55), 0.72));
    }
    return env;
  }

  function sampleEnvelope(env, tSec, durationSec) {
    if (!env || !env.length || durationSec <= 0) return 0;
    const t = Math.max(0, Math.min(1, tSec / durationSec));
    const exact = t * (env.length - 1);
    const i0 = Math.floor(exact);
    const i1 = Math.min(env.length - 1, i0 + 1);
    const f = exact - i0;
    return env[i0] * (1 - f) + env[i1] * f;
  }

  async function rebuildDenoisedBuffer(force = false) {
    if (!Engine.originalBuffer) return;
    if (Engine.denoiseBusy) {
      Engine.pendingDenoise = true;
      return;
    }
    // Long files take seconds of STFT, so during playback they stay deferred —
    // the multiband live chain already carries the change. Short files rebuild
    // straight away and get spliced into playback.
    const wasPlaying = Engine.playing;
    if (wasPlaying && !force && Engine.originalBuffer.duration > 5 * 60) {
      Engine.pendingDenoise = true;
      return;
    }

    Engine.pendingDenoise = false;
    Engine.denoiseReady = false;
    Engine.denoiseBusy = true;
    const token = ++Engine.denoiseToken;
    const amount = noiseAmount(Engine.settings);

    let next;
    if (amount <= 0.001) {
      next = Engine.originalBuffer;
    } else {
      // AI Smart Mode needs a fresh look at the recording before it decides.
      if (
        Engine.settings &&
        Engine.settings.noise &&
        Engine.settings.noise.aiSmart &&
        !Engine.noiseProfile
      ) {
        try {
          Engine.noiseProfile = measureNoiseProfile(Engine.originalBuffer);
        } catch (_) {
          Engine.noiseProfile = null;
        }
      }
      await new Promise((r) => setTimeout(r, 16));
      if (token !== Engine.denoiseToken) {
        Engine.denoiseBusy = false;
        return;
      }
      try {
        // Chunked async denoise — keeps UI alive on large files.
        next = await spectralDenoiseAsync(Engine.originalBuffer, amount, token, {
          forceFull: force,
          cfg: noiseConfig(Engine.settings),
        });
        if (next == null) {
          Engine.denoiseBusy = false;
          return;
        }
      } catch (_) {
        next = Engine.originalBuffer;
      }
    }

    if (token !== Engine.denoiseToken) {
      Engine.denoiseBusy = false;
      return;
    }
    Engine.buffer = next;
    Engine.denoiseReady = true;
    Engine.lastDenoiseMs = Date.now();
    Engine.denoiseBusy = false;
    // While the user is holding the dry-listen button, park the new processed
    // buffer for later and keep playing the untouched original.
    if (Engine.fxBypass) {
      if (next !== Engine.originalBuffer) {
        Engine._bypassSavedBuffer = next;
        Engine.buffer = Engine.originalBuffer;
      }
    } else if (wasPlaying && Engine.playing) {
      // Splice the new audio in mid-playback so the change is heard without
      // stopping. Bails out on its own if playback already ended.
      hotSwapBuffer();
    }
    // The live chain backs off once the deep clean is baked in, so it has to be
    // re-evaluated here or the two would stack up and over-process.
    if (!Engine.fxBypass && Engine.settings) applyLivePolish(Engine.settings);

    if (Engine.pendingDenoise) {
      scheduleDenoise(true);
    }
  }

  function scheduleDenoise(immediate = false) {
    if (Engine.denoiseTimer) clearTimeout(Engine.denoiseTimer);
    Engine.pendingDenoise = true;
    if (Engine.denoiseBusy) return;

    // While playing, wait a little longer: the point is to rebuild once the
    // slider has settled, not on every pixel of the drag.
    const delay = immediate ? 40 : Engine.playing ? 650 : 420;
    Engine.denoiseTimer = setTimeout(() => {
      Engine.denoiseTimer = null;
      if (Engine.pendingDenoise) {
        rebuildDenoisedBuffer();
      }
    }, delay);
  }

  window.DengsaziEngine = {
    /**
     * Browser file picker — never copies 650MB into Dart.
     * Accepts audio + video; only the audio track is used (no video frames).
     * Large files use MediaElement streaming (no full PCM decode).
     */
    pickAndLoad() {
      return new Promise((resolve, reject) => {
        const input = document.createElement('input');
        input.type = 'file';
        input.accept =
          'audio/*,video/*,.mp3,.wav,.m4a,.aac,.flac,.ogg,.wma,' +
          '.mp4,.mov,.webm,.mkv,.avi,.m4v,.3gp,.mpeg,.mpg';
        input.style.position = 'fixed';
        input.style.left = '-9999px';
        document.body.appendChild(input);

        const done = (fn, arg) => {
          try {
            if (input.parentNode) input.parentNode.removeChild(input);
          } catch (_) {}
          fn(arg);
        };

        input.onchange = async () => {
          // Resume before any await so iOS still counts the user gesture.
          try {
            const ctx = ensureCtx();
            if (ctx.state === 'suspended') ctx.resume();
          } catch (_) {}

          try {
            const file = input.files && input.files[0];
            if (!file) {
              done(reject, new Error('هیچ فایلێک هەڵنەبژێردرا'));
              return;
            }
            const videoLike = looksLikeVideoFile(file);
            const STREAM_AT = 28 * 1024 * 1024;
            // iOS Safari tabs die well below desktop limits, so decode less.
            const DECODE_MAX = IS_IOS ? 40 * 1024 * 1024 : 90 * 1024 * 1024;

            const streamFallback = async (cause) => {
              try {
                const result = await this.loadMediaFile(file);
                result.name = file.name;
                result.size = file.size;
                result.fromVideo = videoLike;
                done(resolve, result);
              } catch (e) {
                done(reject, cause && IS_IOS ? cause : e);
              }
            };

            if (file.size >= STREAM_AT && file.size >= DECODE_MAX) {
              await streamFallback(null);
              return;
            }

            try {
              const ab = await withTimeout(
                file.arrayBuffer(),
                60000,
                'خوێندنەوەی فایل زۆر درێژە کێشا',
              );
              const result = await withTimeout(
                this.loadBytes(new Uint8Array(ab), file.size),
                90000,
                'کردنەوەی دەنگ زۆر درێژە کێشا',
              );
              result.name = file.name;
              result.size = file.size;
              result.streaming = false;
              result.fromVideo = videoLike;
              Engine.sourceFile = file;
              done(resolve, result);
            } catch (e) {
              // Containers Safari won't hand to decodeAudioData (.mov, .mkv…)
              // still play through a media element.
              await streamFallback(e);
            }
          } catch (e) {
            done(reject, e);
          }
        };
        input.oncancel = () => {
          done(reject, new Error('هیچ فایلێک هەڵنەبژێردرا'));
        };
        input.click();
      });
    },

    /**
     * Stream huge files via HTMLAudioElement — avoids OOM crash.
     * Live FX still work; offline denoise/export limited.
     */
    async loadMediaFile(file) {
      const ctx = ensureCtx();
      if (ctx.state === 'suspended') await ctx.resume();
      this.stop();
      clearMediaElement();
      if (Engine._deferredDenoiseTimer) {
        clearTimeout(Engine._deferredDenoiseTimer);
        Engine._deferredDenoiseTimer = null;
      }
      Engine.originalBuffer = null;
      Engine.buffer = null;
      Engine.denoiseReady = true;
      Engine.pendingDenoise = false;
      Engine.denoiseBusy = false;
      Engine.streaming = true;

      Engine.mediaUrl = URL.createObjectURL(file);
      Engine.sourceFile = file;
      let audio = createMediaEl(file);
      audio.src = Engine.mediaUrl;

      const failMsg =
        'نەتوانرا ئەم فایلە باربکرێت. تکایە فۆرماتێکی تر تاقی بکەرەوە (MP4/M4A/MP3).';
      try {
        await waitForMediaReady(audio, 45000, failMsg);
      } catch (first) {
        // iOS drops the first blob load of a freshly exported library video.
        try {
          if (audio.parentNode) audio.parentNode.removeChild(audio);
        } catch (_) {}
        try {
          URL.revokeObjectURL(Engine.mediaUrl);
        } catch (_) {}
        Engine.mediaUrl = URL.createObjectURL(file);
        audio = createMediaEl(file);
        audio.src = Engine.mediaUrl;
        try {
          await waitForMediaReady(audio, 45000, failMsg);
        } catch (second) {
          try {
            if (audio.parentNode) audio.parentNode.removeChild(audio);
          } catch (_) {}
          clearMediaElement();
          throw second;
        }
      }

      Engine.mediaEl = audio;
      Engine.mediaSource = ctx.createMediaElementSource(audio);
      Engine.mediaSource.connect(Engine.nodes.input);
      audio.loop = !!Engine.loop;
      audio.onended = () => {
        // With HTMLMediaElement.loop the ended event is not fired.
        Engine.playing = false;
        Engine.offsetSec = 0;
      };

      const dur = Number.isFinite(audio.duration) ? audio.duration : 0;
      Engine.envelope = placeholderEnvelope(dur);
      Engine.envelopeDuration = dur;
      Engine.noiseProfile = null;
      Engine.offsetSec = 0;

      if (Engine.settings) {
        applyLivePolish(Engine.settings);
        Engine.lastNoiseKey = noiseKey(Engine.settings);
      }

      return {
        duration: dur,
        peaks: placeholderPeaks(),
        envelope: Engine.envelope,
        streaming: true,
        name: file.name || 'audio',
        size: file.size || 0,
      };
    },

    async loadBytes(bytes, allowUpTo) {
      const ctx = ensureCtx();
      if (ctx.state === 'suspended') await ctx.resume();
      this.stop();
      clearMediaElement();
      if (Engine._deferredDenoiseTimer) {
        clearTimeout(Engine._deferredDenoiseTimer);
        Engine._deferredDenoiseTimer = null;
      }

      // Hard safety: never decode huge blobs in-memory (OOM).
      const decodeCap = Math.max(
        28 * 1024 * 1024,
        Number(allowUpTo) || 0,
        IS_IOS ? 40 * 1024 * 1024 : 90 * 1024 * 1024,
      );
      if (bytes && bytes.byteLength > decodeCap) {
        throw new Error(
          'فایل زۆر گەورەیە بۆ decode. تکایە دووبارە هەڵیبژێرە (streaming).',
        );
      }

      const ab =
        bytes.byteOffset === 0 && bytes.byteLength === bytes.buffer.byteLength
          ? bytes.buffer.slice(0)
          : bytes.buffer.slice(
              bytes.byteOffset,
              bytes.byteOffset + bytes.byteLength,
            );

      Engine.originalBuffer = await ctx.decodeAudioData(ab);
      Engine.buffer = Engine.originalBuffer;
      Engine.noiseProfile = null;
      Engine.offsetSec = 0;
      Engine.denoiseReady = true;
      Engine.pendingDenoise = false;
      Engine.denoiseBusy = false;
      Engine.streaming = false;

      const peaks = peaksFromBufferFast(Engine.originalBuffer);
      Engine.envelope = buildEnvelopeFast(Engine.originalBuffer);
      Engine.envelopeDuration = Engine.originalBuffer.duration;

      if (Engine.settings) {
        applyLivePolish(Engine.settings);
        Engine.lastNoiseKey = noiseKey(Engine.settings);
        const dur = Engine.originalBuffer.duration;
        if (noiseAmount(Engine.settings) > 0.001 && dur < 8 * 60) {
          Engine._deferredDenoiseTimer = setTimeout(() => {
            Engine._deferredDenoiseTimer = null;
            if (!Engine.playing && Engine.originalBuffer) scheduleDenoise(false);
          }, 2000);
        }
      }

      return {
        duration: Engine.originalBuffer.duration,
        peaks: peaks,
        envelope: Engine.envelope,
        streaming: false,
      };
    },

    /**
     * What AI Smart Mode decided, for the UI readout. Runs the measurement on
     * demand so the panel can show it without waiting for a denoise pass.
     */
    noiseAnalysis() {
      if (!Engine.originalBuffer) return null;
      if (!Engine.noiseProfile) {
        try {
          Engine.noiseProfile = measureNoiseProfile(Engine.originalBuffer);
        } catch (_) {
          return null;
        }
      }
      const p = Engine.noiseProfile;
      if (!p) return null;
      const cfg = noiseConfig(Engine.settings);
      return {
        floor: p.floor,
        tilt: p.tilt,
        rumble: p.rumble,
        snr: p.snr,
        threshold: cfg.threshold,
        sensitivity: cfg.sensitivity,
        voiceProtect: cfg.voiceProtect,
        wind: cfg.wind,
        hiss: cfg.hiss,
        artifact: cfg.artifact,
      };
    },

    /** Live FX only — does not start offline denoise (fast path after load). */
    applyLive(settings) {
      ensureCtx();
      Engine.settings = settings;
      if (Engine.fxBypass) {
        applyDryPolish();
        return;
      }
      applyLivePolish(settings);
      Engine.lastNoiseKey = noiseKey(settings);
    },

    apply(settings) {
      ensureCtx();
      const nextNoiseKey = noiseKey(settings);
      const shouldRebuild = nextNoiseKey !== Engine.lastNoiseKey;
      Engine.settings = settings;
      if (Engine.fxBypass) {
        // Keep the dry listen going; store settings so release restores them.
        applyDryPolish();
        if (shouldRebuild) Engine.lastNoiseKey = nextNoiseKey;
        return;
      }
      applyLivePolish(settings);
      if (shouldRebuild) {
        Engine.lastNoiseKey = nextNoiseKey;
        Engine.denoiseReady = noiseAmount(settings) <= 0.001;
        const dur = Engine.originalBuffer ? Engine.originalBuffer.duration : 0;
        // Streaming / no PCM buffer: live polish only.
        if (Engine.streaming || !Engine.originalBuffer) {
          Engine.denoiseReady = true;
        } else if (dur > 0 && dur <= 8 * 60) {
          scheduleDenoise();
        } else {
          Engine.denoiseReady = true;
          Engine.buffer = Engine.originalBuffer;
        }
      } else if (noiseAmount(settings) <= 0.001) {
        Engine.denoiseReady = true;
      }
    },

    /** Toggle seamless loop. Takes effect immediately on the active source. */
    setLoop(on) {
      Engine.loop = !!on;
      if (Engine.source) {
        try {
          Engine.source.loop = Engine.loop;
        } catch (_) {}
      }
      if (Engine.mediaEl) {
        try {
          Engine.mediaEl.loop = Engine.loop;
        } catch (_) {}
      }
      return Engine.loop;
    },

    isLooping() {
      return !!Engine.loop;
    },

    /**
     * Hold-to-hear-original. Turns every FX module off and, when a spectral
     * denoise is baked into the buffer, splices the untouched original back in
     * so the A/B is genuine. Release restores settings and the processed buffer.
     */
    setFxBypass(on) {
      ensureCtx();
      const want = !!on;
      if (Engine.fxBypass === want) return Engine.fxBypass;
      Engine.fxBypass = want;

      if (want) {
        applyDryPolish();
        if (
          Engine.originalBuffer &&
          !Engine.streaming &&
          Engine.buffer &&
          Engine.buffer !== Engine.originalBuffer
        ) {
          Engine._bypassSavedBuffer = Engine.buffer;
          Engine.buffer = Engine.originalBuffer;
          if (Engine.playing) hotSwapBuffer();
        }
      } else {
        if (Engine._bypassSavedBuffer) {
          Engine.buffer = Engine._bypassSavedBuffer;
          Engine._bypassSavedBuffer = null;
          if (Engine.playing && !Engine.streaming) hotSwapBuffer();
        }
        if (Engine.settings) applyLivePolish(Engine.settings);
        if (Engine.settings && Engine.settings.noise && Engine.settings.noise.enabled) {
          if (Engine.playing) startNrGate();
        }
      }
      return Engine.fxBypass;
    },

    isFxBypassed() {
      return !!Engine.fxBypass;
    },

    async play() {
      const ctx = ensureCtx();
      if (Engine.playing) return true;

      // ---- Streaming (huge files) ----
      // Start the element before awaiting anything: iOS only accepts play()
      // while the tap is still the active user gesture.
      if (Engine.streaming && Engine.mediaEl) {
        const el = Engine.mediaEl;
        el.muted = false;
        el.volume = 1;
        el.loop = !!Engine.loop;
        let started = null;
        try {
          started = el.play();
        } catch (_) {}
        if (ctx.state === 'suspended') {
          try {
            ctx.resume();
          } catch (_) {}
        }
        try {
          if (started) await started;
          Engine.playing = true;
          if (Engine.fxBypass) applyDryPolish();
          else if (Engine.settings) applyLivePolish(Engine.settings);
          if (!Engine.graphBypassed) watchForSilentGraph();
          return true;
        } catch (e) {
          Engine.playing = false;
          throw e;
        }
      }

      if (ctx.state === 'suspended') await ctx.resume();

      if (!Engine.buffer && !Engine.originalBuffer) return false;

      const durSec = Engine.originalBuffer ? Engine.originalBuffer.duration : 0;
      const allowWait =
        !Engine.fxBypass &&
        Engine.settings?.noise?.enabled &&
        durSec > 0 &&
        durSec <= 90 &&
        (Engine.pendingDenoise || Engine.denoiseBusy || !Engine.denoiseReady);

      if (allowWait) {
        scheduleDenoise(true);
        await waitForDenoise(durSec > 60 ? 2500 : 1800);
      }

      if (!Engine.denoiseReady || Engine.denoiseBusy || !Engine.buffer) {
        Engine.buffer = Engine.originalBuffer;
      }

      // While holding the dry button, always play the untouched original.
      const buf = Engine.fxBypass
        ? Engine.originalBuffer || Engine.buffer
        : Engine.buffer || Engine.originalBuffer;
      stopSourceKeepOffset();
      attachBufferSource(buf, Engine.offsetSec);
      Engine.playing = true;
      if (Engine.fxBypass) applyDryPolish();
      else if (Engine.settings) applyLivePolish(Engine.settings);
      return true;
    },

    pause() {
      if (!Engine.playing) return;
      stopNrGate();
      if (Engine._silenceTimer) {
        clearInterval(Engine._silenceTimer);
        Engine._silenceTimer = null;
      }
      if (Engine.streaming && Engine.mediaEl) {
        Engine.offsetSec = Engine.mediaEl.currentTime || 0;
        Engine.mediaEl.pause();
        Engine.playing = false;
        Engine._envL = 0;
        Engine._envR = 0;
        return;
      }
      Engine.offsetSec = currentPosition();
      Engine.playing = false;
      stopSourceKeepOffset();
      Engine._envL = 0;
      Engine._envR = 0;
      if (Engine.pendingDenoise) scheduleDenoise(true);
    },

    stop() {
      Engine.playing = false;
      Engine.offsetSec = 0;
      stopNrGate();
      if (Engine._silenceTimer) {
        clearInterval(Engine._silenceTimer);
        Engine._silenceTimer = null;
      }
      if (Engine.streaming && Engine.mediaEl) {
        Engine.mediaEl.pause();
        try {
          Engine.mediaEl.currentTime = 0;
        } catch (_) {}
        Engine._envL = 0;
        Engine._envR = 0;
        return;
      }
      stopSourceKeepOffset();
      Engine._envL = 0;
      Engine._envR = 0;
      if (Engine.pendingDenoise) scheduleDenoise(true);
    },

    seek(seconds) {
      if (Engine.streaming && Engine.mediaEl) {
        const dur = Number.isFinite(Engine.mediaEl.duration)
          ? Engine.mediaEl.duration
          : 0;
        Engine.mediaEl.currentTime = Math.max(0, Math.min(dur, seconds));
        Engine.offsetSec = Engine.mediaEl.currentTime;
        return;
      }
      const dur = Engine.buffer ? Engine.buffer.duration : 0;
      Engine.offsetSec = Math.max(0, Math.min(dur, seconds));
      if (Engine.playing) {
        Engine.playing = false;
        stopSourceKeepOffset();
        this.play();
      }
    },

    getPosition() {
      return currentPosition();
    },

    getDuration() {
      if (Engine.streaming && Engine.mediaEl) {
        return Number.isFinite(Engine.mediaEl.duration)
          ? Engine.mediaEl.duration
          : 0;
      }
      return Engine.originalBuffer
        ? Engine.originalBuffer.duration
        : Engine.buffer
          ? Engine.buffer.duration
          : 0;
    },

    isPlaying() {
      return !!Engine.playing;
    },

    isStreaming() {
      return !!Engine.streaming;
    },

    /** Live stereo VU 0..1 — sampled from dense envelope at playhead. */
    getLevels() {
      if (!Engine.playing) {
        Engine._envL = (Engine._envL || 0) * 0.82;
        Engine._envR = (Engine._envR || 0) * 0.82;
        if (Engine._envL < 0.01) Engine._envL = 0;
        if (Engine._envR < 0.01) Engine._envR = 0;
        return { l: Engine._envL, r: Engine._envR };
      }

      // Streaming / huge files: analyser only (no PCM buffer).
      if (Engine.streaming || !Engine.originalBuffer) {
        const heard = analyserInstant(
          Engine.nodes && Engine.nodes.analyser,
          Engine._meterBuf,
        );
        const vol =
          Engine.nodes && Engine.nodes.master
            ? Math.abs(Engine.nodes.master.gain.value)
            : 1;
        let level = Math.min(1, heard * Math.max(0.25, Math.min(1.5, vol)));
        const t = currentPosition();
        // Bypassed graph means the analyser sees nothing; drive the VU from the
        // placeholder envelope so the meters still track playback.
        if (Engine.graphBypassed) {
          level = Math.max(
            level,
            sampleEnvelope(Engine.envelope, t, Engine.envelopeDuration || 0),
          );
        }
        const wobble = 0.04 * Math.sin(t * 38);
        Engine._envL = meterBallistics(Engine._envL || 0, level * (1 + wobble));
        Engine._envR = meterBallistics(
          Engine._envR || 0,
          level * (1 - wobble * 0.7),
        );
        return { l: Engine._envL, r: Engine._envR };
      }

      const dur = Engine.envelopeDuration ||
        (Engine.originalBuffer ? Engine.originalBuffer.duration : 0);
      const t = currentPosition();

      let level = sampleEnvelope(Engine.envelope, t, dur);
      const live = bufferInstant();
      level = Math.max(level, (live.l + live.r) * 0.5);

      const heard = analyserInstant(
        Engine.nodes && Engine.nodes.analyser,
        Engine._meterBuf,
      );
      if (heard > 0.02) {
        level = Math.max(level * 0.55 + heard * 0.45, level * 0.85);
      }

      const vol =
        Engine.nodes && Engine.nodes.master
          ? Math.abs(Engine.nodes.master.gain.value)
          : 1;
      level = Math.min(1, level * Math.max(0.25, Math.min(1.5, vol)));

      const wobble = 0.04 * Math.sin(t * 38);
      const targetL = Math.min(1, level * (1 + wobble));
      const targetR = Math.min(1, level * (1 - wobble * 0.7));

      Engine._envL = meterBallistics(Engine._envL || 0, targetL);
      Engine._envR = meterBallistics(Engine._envR || 0, targetR);
      return { l: Engine._envL, r: Engine._envR };
    },

    /** True when iOS forced plain playback and live FX are not audible. */
    isGraphBypassed() {
      return !!Engine.graphBypassed;
    },

    /** Sample envelope at absolute time (for Flutter-side meters). */
    getEnvelopeLevel(tSec) {
      const dur = Engine.envelopeDuration ||
        (Engine.originalBuffer ? Engine.originalBuffer.duration : 0);
      return sampleEnvelope(Engine.envelope, tSec, dur);
    },

    /**
     * Fast professional export buffer:
     * - Uses already-denoised PCM if ready (no long STFT wait)
     * - Otherwise original + offline EQ/FX (same sound as live polish)
     * - Renders at 44.1 kHz mono for quick MP3 encode
     */
    async exportProcessedBuffer() {
      ensureCtx();
      setExportProgress('render', 0.02);
      // Offline render is many times faster than realtime — always prefer it.
      if (Engine.streaming && !Engine.originalBuffer && Engine.sourceFile) {
        try {
          setExportProgress('decode', 0.05);
          await tryDecodeSourceFile(120 * 1024 * 1024);
        } catch (_) {}
      }
      if (Engine.streaming || !Engine.originalBuffer) {
        throw new Error('STREAMING_EXPORT');
      }
      // Very long files can still export offline if decode succeeded.
      if (Engine.originalBuffer.duration > 95 * 60) {
        throw new Error('STREAMING_EXPORT');
      }
      this.pause();
      setExportProgress('render', 0.16);

      const s = Engine.settings || {};
      // Never block export on spectral denoise (that can take minutes).
      // Prefer ready denoise buffer; else original + offline filters.
      if (noiseAmount(s) > 0.001 && Engine.denoiseBusy) {
        await waitForDenoise(400);
      }
      const sourceBuffer =
        Engine.denoiseReady && Engine.buffer
          ? Engine.buffer
          : Engine.originalBuffer;

      try {
        const rendered = await renderOffline(sourceBuffer, s, { fast: true });
        setExportProgress('render', 0.74);
        return rendered;
      } catch (_) {
        throw new Error('STREAMING_EXPORT');
      }
    },

    /** @deprecated use exportMp3 — kept for compatibility */
    async exportWav() {
      const rendered = await this.exportProcessedBuffer();
      return audioBufferToWav(rendered);
    },

    /** Export processed audio as MP3 bytes (fast path). */
    async exportMp3() {
      const rendered = await this.exportProcessedBuffer();
      setExportProgress('encode', 0.0);
      return audioBufferToMp3Async(rendered, 160);
    },

    /** Export progress for the UI: {stage, progress 0..1}. */
    getExportProgress() {
      return {
        stage: Engine.exportStage || '',
        progress: Engine.exportProgress || 0,
      };
    },

    /**
     * Downloads processed audio. Format follows the filename extension:
     * `.wav` → lossless WAV, otherwise MP3.
     */
    async downloadWav(filename, settings) {
      if (settings) {
        Engine.settings = settings;
        try {
          applyLivePolish(settings);
        } catch (_) {}
      }

      let outName = filename || 'dengsazi_pro.mp3';
      const wantWav = /\.wav$/i.test(outName);
      if (wantWav) {
        outName = outName.replace(/\.(mp3|webm|m4a|mp4|ogg|flac)$/i, '.wav');
        if (!/\.wav$/i.test(outName)) outName += '.wav';
      } else {
        outName = outName.replace(/\.(wav|webm|m4a|mp4|ogg|flac)$/i, '.mp3');
        if (!/\.mp3$/i.test(outName)) outName += '.mp3';
      }

      let bytes = null;
      setExportProgress('start', 0);

      try {
        bytes = wantWav ? await this.exportWav() : await this.exportMp3();
      } catch (e) {
        const msg = e && e.message ? String(e.message) : String(e);
        if (
          msg.indexOf('STREAMING_EXPORT') >= 0 ||
          Engine.streaming ||
          Engine.mediaEl ||
          Engine.sourceFile
        ) {
          bytes = wantWav
            ? await exportStreamingAsWav()
            : await exportStreamingAsMp3();
        } else {
          throw e;
        }
      }

      if (!bytes || !bytes.byteLength) {
        throw new Error('هیچ داتایەکی دەنگ بۆ خەزنکردن دروست نەبوو');
      }

      const mime = wantWav ? 'audio/wav' : 'audio/mpeg';
      setExportProgress('save', 0.98);

      if (typeof window.showSaveFilePicker === 'function') {
        try {
          const handle = await window.showSaveFilePicker({
            suggestedName: outName,
            types: [
              wantWav
                ? {
                    description: 'WAV audio',
                    accept: { 'audio/wav': ['.wav'] },
                  }
                : {
                    description: 'MP3 audio',
                    accept: { 'audio/mpeg': ['.mp3'] },
                  },
            ],
          });
          outName = handle.name || outName;
          if (wantWav) {
            if (!/\.wav$/i.test(outName)) outName += '.wav';
          } else if (!/\.mp3$/i.test(outName)) {
            outName += '.mp3';
          }
          const writable = await handle.createWritable();
          await writable.write(bytes);
          await writable.close();
          setExportProgress('save', 1.0);
          return { ok: true, bytes: bytes.byteLength, name: outName };
        } catch (err) {
          if (err && err.name === 'AbortError') {
            throw new Error('خەزنکردن هەڵوەشایەوە');
          }
        }
      }

      const copy = bytes.buffer.slice(
        bytes.byteOffset,
        bytes.byteOffset + bytes.byteLength,
      );
      const blob = new Blob([copy], { type: mime });

      // iOS Safari ignores the download attribute; the share sheet is the only
      // way to get the file into Files / another app.
      if (IS_IOS && typeof navigator.share === 'function') {
        try {
          const shareFile = new File([blob], outName, { type: mime });
          if (
            typeof navigator.canShare !== 'function' ||
            navigator.canShare({ files: [shareFile] })
          ) {
            await navigator.share({ files: [shareFile], title: outName });
            setExportProgress('save', 1.0);
            return { ok: true, bytes: bytes.byteLength, name: outName };
          }
        } catch (err) {
          if (err && err.name === 'AbortError') {
            throw new Error('خەزنکردن هەڵوەشایەوە');
          }
        }
      }

      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = outName;
      a.style.display = 'none';
      document.body.appendChild(a);
      a.click();
      setTimeout(function () {
        URL.revokeObjectURL(url);
        a.remove();
      }, 1500);
      setExportProgress('save', 1.0);
      return { ok: true, bytes: bytes.byteLength, name: outName };
    },

    dispose() {
      this.stop();
      clearMediaElement();
      if (Engine.denoiseTimer) clearTimeout(Engine.denoiseTimer);
      if (Engine._reverbTimer) {
        clearTimeout(Engine._reverbTimer);
        Engine._reverbTimer = null;
      }
      if (Engine._deferredDenoiseTimer) {
        clearTimeout(Engine._deferredDenoiseTimer);
        Engine._deferredDenoiseTimer = null;
      }
      Engine.denoiseBusy = false;
      Engine.pendingDenoise = false;
      if (Engine.ctx) {
        try {
          Engine.ctx.close();
        } catch (_) {}
      }
      Engine.ctx = null;
      Engine.originalBuffer = null;
      Engine.buffer = null;
      Engine.nodes = null;
    },
  };

  function writeString(view, offset, str) {
    for (let i = 0; i < str.length; i++) {
      view.setUint8(offset + i, str.charCodeAt(i));
    }
  }

  function floatTo16BitPCM(float32) {
    const n = float32.length;
    const out = new Int16Array(n);
    for (let i = 0; i < n; i++) {
      let s = Math.max(-1, Math.min(1, float32[i]));
      out[i] = s < 0 ? (s * 0x8000) | 0 : (s * 0x7fff) | 0;
    }
    return out;
  }

  /** Encode AudioBuffer → MP3 via lamejs (always audio-only). */
  function audioBufferToMp3(buffer, kbps) {
    // Sync wrapper for rare callers.
    kbps = kbps || 160;
    const lame = typeof lamejs !== 'undefined' ? lamejs : window.lamejs;
    if (!lame || !lame.Mp3Encoder) {
      throw new Error('لایبرەری MP3 بارنەکراوە — پەڕەکە نوێ بکەرەوە (Ctrl+Shift+R)');
    }
    const sampleRate = buffer.sampleRate;
    const encoder = new lame.Mp3Encoder(1, sampleRate, kbps);
    const mono = mixBufferToMonoInt16(buffer);
    return encodeMonoMp3(encoder, mono);
  }

  function mixBufferToMonoInt16(buffer) {
    const n = buffer.length;
    const out = new Int16Array(n);
    const L = buffer.getChannelData(0);
    const R = buffer.numberOfChannels > 1 ? buffer.getChannelData(1) : null;
    for (let i = 0; i < n; i++) {
      let s = R ? (L[i] + R[i]) * 0.5 : L[i];
      s = Math.max(-1, Math.min(1, s));
      out[i] = s < 0 ? (s * 0x8000) | 0 : (s * 0x7fff) | 0;
    }
    return out;
  }

  function encodeMonoMp3(encoder, mono) {
    const block = 1152;
    const parts = [];
    for (let i = 0; i < mono.length; i += block) {
      const chunk = mono.subarray(i, Math.min(i + block, mono.length));
      const mp3buf = encoder.encodeBuffer(chunk);
      if (mp3buf && mp3buf.length > 0) {
        parts.push(
          mp3buf instanceof Uint8Array ? mp3buf : new Uint8Array(mp3buf),
        );
      }
    }
    const flush = encoder.flush();
    if (flush && flush.length > 0) {
      parts.push(flush instanceof Uint8Array ? flush : new Uint8Array(flush));
    }
    let total = 0;
    for (let i = 0; i < parts.length; i++) total += parts[i].length;
    const out = new Uint8Array(total);
    let o = 0;
    for (let i = 0; i < parts.length; i++) {
      out.set(parts[i], o);
      o += parts[i].length;
    }
    if (!out.byteLength) {
      throw new Error('دروستکردنی MP3 سەرکەوتوو نەبوو');
    }
    setExportProgress('encode', 1.0);
    return out;
  }

  /** Async MP3 encode — yields so UI stays responsive; mono 160kbps = fast. */
  async function audioBufferToMp3Async(buffer, kbps) {
    kbps = kbps || 160;
    const lame = typeof lamejs !== 'undefined' ? lamejs : window.lamejs;
    if (!lame || !lame.Mp3Encoder) {
      throw new Error('لایبرەری MP3 بارنەکراوە — پەڕەکە نوێ بکەرەوە (Ctrl+Shift+R)');
    }
    const sampleRate = buffer.sampleRate;
    const encoder = new lame.Mp3Encoder(1, sampleRate, kbps);
    const mono = mixBufferToMonoInt16(buffer);
    const block = 1152;
    const parts = [];
    let frames = 0;
    for (let i = 0; i < mono.length; i += block) {
      const chunk = mono.subarray(i, Math.min(i + block, mono.length));
      const mp3buf = encoder.encodeBuffer(chunk);
      if (mp3buf && mp3buf.length > 0) {
        parts.push(
          mp3buf instanceof Uint8Array ? mp3buf : new Uint8Array(mp3buf),
        );
      }
      frames++;
      // Yield every ~40 frames (~1s of audio) to keep the tab responsive.
      if (frames % 40 === 0) {
        setExportProgress('encode', i / mono.length);
        await new Promise(function (r) {
          setTimeout(r, 0);
        });
      }
    }
    const flush = encoder.flush();
    if (flush && flush.length > 0) {
      parts.push(flush instanceof Uint8Array ? flush : new Uint8Array(flush));
    }
    let total = 0;
    for (let i = 0; i < parts.length; i++) total += parts[i].length;
    const out = new Uint8Array(total);
    let o = 0;
    for (let i = 0; i < parts.length; i++) {
      out.set(parts[i], o);
      o += parts[i].length;
    }
    if (!out.byteLength) {
      throw new Error('دروستکردنی MP3 سەرکەوتوو نەبوو');
    }
    return out;
  }

  /**
   * Streaming/MP4 path → always MP3:
   * 1) ScriptProcessor encodes MP3 during playback (single pass, fastest)
   * 2) fallback: MediaRecorder capture → decode → mp3
   */
  async function exportStreamingAsMp3() {
    const ctx = ensureCtx();
    if (ctx.state === 'suspended') await ctx.resume();

    // Preferred: single-pass realtime capture+encode.
    try {
      return await captureStreamingMp3WithProcessor();
    } catch (_) {
      // Fall through to robust fallback.
    }

    // Fallback: record container then decode+encode MP3.
    try {
      const recorded = await recordStreamingAudio();
      setExportProgress('decode', 0.82);
      const ab = recorded.bytes.buffer.slice(
        recorded.bytes.byteOffset,
        recorded.bytes.byteOffset + recorded.bytes.byteLength,
      );
      const decoded = await ctx.decodeAudioData(ab);
      setExportProgress('encode', 0.0);
      return audioBufferToMp3Async(decoded, 160);
    } catch (_) {
      throw new Error('نەتوانرا MP3 بۆ فایلی گەورە دروست بکرێت');
    }
  }

  /** Streaming/MP4 path → WAV (record → decode → pcm wav). */
  async function exportStreamingAsWav() {
    const ctx = ensureCtx();
    if (ctx.state === 'suspended') await ctx.resume();
    try {
      const recorded = await recordStreamingAudio();
      setExportProgress('decode', 0.82);
      const ab = recorded.bytes.buffer.slice(
        recorded.bytes.byteOffset,
        recorded.bytes.byteOffset + recorded.bytes.byteLength,
      );
      const decoded = await ctx.decodeAudioData(ab);
      setExportProgress('encode', 0.0);
      return audioBufferToWav(decoded);
    } catch (_) {
      throw new Error('نەتوانرا WAV بۆ فایلی گەورە دروست بکرێت');
    }
  }

  async function captureStreamingMp3WithProcessor() {
    const ctx = ensureCtx();
    if (ctx.state === 'suspended') await ctx.resume();
    if (!Engine.nodes || !Engine.nodes.master) {
      throw new Error('هیچ دەنگێک بۆ خەزنکردن نییە');
    }
    const el = Engine.mediaEl;
    if (!el && !Engine.sourceFile) {
      throw new Error('هیچ دەنگێک بۆ خەزنکردن نییە');
    }

    let playEl = el;
    let tempSource = null;
    let tempUrl = null;
    if (!playEl) {
      tempUrl = URL.createObjectURL(Engine.sourceFile);
      playEl = new Audio();
      playEl.src = tempUrl;
      await new Promise(function (resolve, reject) {
        playEl.onloadedmetadata = resolve;
        playEl.onerror = function () {
          reject(new Error('نەتوانرا دەنگ بۆ MP3 باربکرێت'));
        };
      });
      tempSource = ctx.createMediaElementSource(playEl);
      tempSource.connect(Engine.nodes.input);
    }

    const lame = typeof lamejs !== 'undefined' ? lamejs : window.lamejs;
    if (!lame || !lame.Mp3Encoder) {
      throw new Error('لایبرەری MP3 بارنەکراوە');
    }

    const sampleRate = ctx.sampleRate;
    // Mono 160 kbps = faster encode while preserving speech quality.
    const encoder = new lame.Mp3Encoder(1, sampleRate, 160);
    const parts = [];
    const bufferSize = 4096;
    const processor = ctx.createScriptProcessor(bufferSize, 2, 2);
    const silent = ctx.createGain();
    silent.gain.value = 0;
    const monoBuf = new Int16Array(bufferSize);

    processor.onaudioprocess = function (e) {
      const input = e.inputBuffer;
      const l = input.getChannelData(0);
      const r = input.numberOfChannels > 1 ? input.getChannelData(1) : l;
      const n = l.length;
      for (let i = 0; i < n; i++) {
        let s = (l[i] + r[i]) * 0.5;
        s = Math.max(-1, Math.min(1, s));
        monoBuf[i] = s < 0 ? (s * 0x8000) | 0 : (s * 0x7fff) | 0;
      }
      const mp3buf = encoder.encodeBuffer(monoBuf.subarray(0, n));
      if (mp3buf && mp3buf.length > 0) {
        parts.push(
          mp3buf instanceof Uint8Array ? mp3buf : new Uint8Array(mp3buf),
        );
      }
    };

    Engine.nodes.master.connect(processor);
    processor.connect(silent);
    silent.connect(ctx.destination);

    const restoreAt = el ? el.currentTime || 0 : 0;
    let progressTimer = null;
    try {
      playEl.pause();
      playEl.currentTime = 0;
      playEl.playbackRate = 1;
      setMonitorMuted(true);
      setExportProgress('record', 0.0);
      await new Promise(function (r) {
        setTimeout(r, 200);
      });
      Engine.playing = true;
      try {
        await playEl.play();
      } catch (_) {
        playEl.muted = true;
        await playEl.play();
        playEl.muted = false;
      }

      const dur = Number.isFinite(playEl.duration) ? playEl.duration : 120;
      progressTimer = setInterval(function () {
        setExportProgress('record', (playEl.currentTime || 0) / (dur || 1));
      }, 250);

      await new Promise(function (resolve) {
        let settled = false;
        const finish = function () {
          if (settled) return;
          settled = true;
          playEl.removeEventListener('ended', finish);
          resolve();
        };
        playEl.addEventListener('ended', finish);
        setTimeout(finish, Math.min(dur * 1000 + 3000, 45 * 60 * 1000));
      });
    } finally {
      if (progressTimer) clearInterval(progressTimer);
      setMonitorMuted(false);
      try {
        playEl.pause();
      } catch (_) {}
      try {
        processor.disconnect();
      } catch (_) {}
      try {
        silent.disconnect();
      } catch (_) {}
      try {
        Engine.nodes.master.disconnect(processor);
      } catch (_) {}
      if (tempSource) {
        try {
          tempSource.disconnect();
        } catch (_) {}
      }
      if (tempUrl) {
        try {
          URL.revokeObjectURL(tempUrl);
        } catch (_) {}
      }
      if (el) {
        try {
          el.currentTime = restoreAt;
        } catch (_) {}
      }
      Engine.playing = false;
      Engine.offsetSec = restoreAt;
    }

    const flush = encoder.flush();
    if (flush && flush.length > 0) {
      parts.push(flush instanceof Uint8Array ? flush : new Uint8Array(flush));
    }
    setExportProgress('encode', 1.0);
    let total = 0;
    for (let i = 0; i < parts.length; i++) total += parts[i].length;
    const out = new Uint8Array(total);
    let o = 0;
    for (let i = 0; i < parts.length; i++) {
      out.set(parts[i], o);
      o += parts[i].length;
    }
    if (!out.byteLength) {
      throw new Error('دروستکردنی MP3 سەرکەوتوو نەبوو');
    }
    return out;
  }

  function audioBufferToWav(buffer) {
    const numChannels = buffer.numberOfChannels;
    const sampleRate = buffer.sampleRate;
    const bitDepth = 16;
    const samples = buffer.length;
    const blockAlign = (numChannels * bitDepth) / 8;
    const byteRate = sampleRate * blockAlign;
    const dataSize = samples * blockAlign;
    const arrayBuffer = new ArrayBuffer(44 + dataSize);
    const view = new DataView(arrayBuffer);

    writeString(view, 0, 'RIFF');
    view.setUint32(4, 36 + dataSize, true);
    writeString(view, 8, 'WAVE');
    writeString(view, 12, 'fmt ');
    view.setUint32(16, 16, true);
    view.setUint16(20, 1, true);
    view.setUint16(22, numChannels, true);
    view.setUint32(24, sampleRate, true);
    view.setUint32(28, byteRate, true);
    view.setUint16(32, blockAlign, true);
    view.setUint16(34, bitDepth, true);
    writeString(view, 36, 'data');
    view.setUint32(40, dataSize, true);

    const channels = [];
    for (let c = 0; c < numChannels; c++) {
      channels.push(buffer.getChannelData(c));
    }

    let offset = 44;
    for (let i = 0; i < samples; i++) {
      for (let c = 0; c < numChannels; c++) {
        let sample = Math.max(-1, Math.min(1, channels[c][i] || 0));
        sample = sample < 0 ? sample * 0x8000 : sample * 0x7fff;
        view.setInt16(offset, sample, true);
        offset += 2;
      }
    }
    return new Uint8Array(arrayBuffer);
  }

  async function renderOffline(srcBuffer, s, opts) {
    opts = opts || {};
    const fast = !!opts.fast;
    // Fast export: 44.1kHz mono — ~2–4× quicker render + MP3 encode.
    const sampleRate = fast ? 44100 : srcBuffer.sampleRate;
    const channels = fast ? 1 : Math.min(2, srcBuffer.numberOfChannels);
    const tailSec = fast ? 1.05 : 2.4;
    const length = Math.ceil((srcBuffer.duration + tailSec) * sampleRate);
    const offline = new OfflineAudioContext(channels, length, sampleRate);

    const input = offline.createGain();
    const hp = offline.createBiquadFilter();
    hp.type = 'highpass';
    hp.frequency.value = 70;

    // Light export-time noise polish (cheap EQ) when NR on but STFT skipped.
    const noiseHp = offline.createBiquadFilter();
    noiseHp.type = 'highpass';
    noiseHp.frequency.value = 70;
    const noiseLp = offline.createBiquadFilter();
    noiseLp.type = 'lowpass';
    noiseLp.frequency.value = 14000;
    const hissShelf = offline.createBiquadFilter();
    hissShelf.type = 'highshelf';
    hissShelf.frequency.value = 6000;
    hissShelf.gain.value = 0;

    const windHp = offline.createBiquadFilter();
    windHp.type = 'highpass';
    windHp.frequency.value = 25;
    windHp.Q.value = 0.6;

    const voiceBand = offline.createBiquadFilter();
    voiceBand.type = 'peaking';
    voiceBand.frequency.value = 1900;
    voiceBand.Q.value = 0.7;
    voiceBand.gain.value = 0;

    const humNotches = [50, 100, 150, 60, 120].map((f) => {
      const nf = offline.createBiquadFilter();
      nf.type = 'notch';
      nf.frequency.value = 4;
      nf.Q.value = 28;
      nf.baseFreq = f;
      return nf;
    });

    // Static counterpart of the live multiband stage. Offline rendering has no
    // detector loop, so these hold the average duck the live chain settles on —
    // the deep cleaning itself is already baked into the buffer by the STFT.
    const nrBands = [
      { type: 'lowshelf', freq: 180 },
      { type: 'peaking', freq: 520, q: 0.85 },
      { type: 'peaking', freq: 2600, q: 0.85 },
      { type: 'highshelf', freq: 5200 },
    ].map((d) => {
      const f = offline.createBiquadFilter();
      f.type = d.type;
      f.frequency.value = d.freq;
      if (d.q) f.Q.value = d.q;
      f.gain.value = 0;
      return f;
    });

    const bassShelf = offline.createBiquadFilter();
    bassShelf.type = 'lowshelf';
    const lowMid = offline.createBiquadFilter();
    lowMid.type = 'peaking';
    lowMid.frequency.value = 320;
    lowMid.Q.value = 0.9;

    const presence = offline.createBiquadFilter();
    presence.type = 'peaking';
    presence.frequency.value = 3200;
    presence.Q.value = 0.85;
    const air = offline.createBiquadFilter();
    air.type = 'highshelf';
    air.frequency.value = 10500;

    const comp = offline.createDynamicsCompressor();
    const dry = offline.createGain();
    const master = offline.createGain();

    const echoInput = offline.createGain();
    const echoDelay1 = offline.createDelay(2.0);
    const echoDelay2 = offline.createDelay(2.0);
    const echoTone = offline.createBiquadFilter();
    echoTone.type = 'lowpass';
    const echoFeedback = offline.createGain();
    const echoWet1 = offline.createGain();
    const echoWet2 = offline.createGain();
    const echoWet = offline.createGain();
    echoFeedback.gain.value = 0;
    echoWet1.gain.value = 0;
    echoWet2.gain.value = 0;

    echoInput.connect(echoDelay1);
    echoDelay1.connect(echoTone);
    echoTone.connect(echoWet1);
    echoTone.connect(echoFeedback);
    echoFeedback.connect(echoDelay1);
    echoFeedback.connect(echoDelay2);
    echoDelay2.connect(echoWet2);
    echoWet1.connect(echoWet);
    echoWet2.connect(echoWet);

    const revInput = offline.createGain();
    const revPreDelay = offline.createDelay(0.5);
    revPreDelay.delayTime.value = 0.02;
    const revPreHp = offline.createBiquadFilter();
    revPreHp.type = 'highpass';
    revPreHp.frequency.value = 130;
    const revPreLp = offline.createBiquadFilter();
    revPreLp.type = 'lowpass';
    revPreLp.frequency.value = 7800;
    const revConvolver = offline.createConvolver();
    revConvolver.normalize = true;
    const revPostHp = offline.createBiquadFilter();
    revPostHp.type = 'highpass';
    revPostHp.frequency.value = 110;
    revPostHp.Q.value = 0.7;
    const revPostDip = offline.createBiquadFilter();
    revPostDip.type = 'peaking';
    revPostDip.frequency.value = 310;
    revPostDip.Q.value = 0.85;
    revPostDip.gain.value = 0;
    const revPostLp = offline.createBiquadFilter();
    revPostLp.type = 'lowpass';
    revPostLp.frequency.value = 7200;
    const revWet = offline.createGain();
    revWet.gain.value = 0;
    const revEarly = [0.012, 0.019, 0.031, 0.047].map((t) => {
      const d = offline.createDelay(0.35);
      d.delayTime.value = t;
      const g = offline.createGain();
      g.gain.value = 0;
      revInput.connect(d);
      d.connect(g);
      g.connect(revWet);
      return { delay: d, gain: g };
    });

    revInput.connect(revPreDelay);
    revPreDelay.connect(revPreHp);
    revPreHp.connect(revPreLp);
    revPreLp.connect(revConvolver);
    revConvolver.connect(revPostHp);
    revPostHp.connect(revPostDip);
    revPostDip.connect(revPostLp);
    revPostLp.connect(revWet);

    let nrChain = input.connect(hp).connect(windHp).connect(noiseHp);
    for (const nf of humNotches) nrChain = nrChain.connect(nf);
    let dynChain = nrChain
      .connect(noiseLp)
      .connect(hissShelf)
      .connect(voiceBand);
    for (const b of nrBands) dynChain = dynChain.connect(b);
    dynChain
      .connect(bassShelf)
      .connect(lowMid)
      .connect(presence)
      .connect(air)
      .connect(comp);
    comp.connect(dry);
    comp.connect(echoInput);
    comp.connect(revInput);
    dry.connect(master);
    echoWet.connect(master);
    revWet.connect(master);
    master.connect(offline.destination);

    if (s.noise && s.noise.enabled) {
      const nc = noiseConfig(s);
      // Wind and hum are surgical filters, so they are always baked in — the
      // spectral pass alone cannot notch mains hum this precisely.
      windHp.frequency.value = lerp(30, 140, nc.wind);
      windHp.Q.value = lerp(0.6, 0.9, nc.wind);
      if (nc.hiss > 0.3) {
        for (const nf of humNotches) {
          nf.frequency.value = nf.baseFreq;
          nf.Q.value = 34;
        }
      }
      voiceBand.gain.value = lerp(0, 1.4, nc.voiceProtect);

      // Modest static version of the live multiband duck: a third of the live
      // ceiling, since a fixed cut cannot tell speech from a gap the way the
      // detector loop can. The STFT has already done the selective work.
      const red = Math.max(0, Math.min(1, noiseAmount(s)));
      const prot = nc.voiceProtect;
      nrBands[0].gain.value = -lerp(0, 7, red) * (0.35 + nc.wind * 0.65);
      nrBands[1].gain.value = -lerp(0, 2.5, red) * (1 - prot * 0.75);
      nrBands[2].gain.value = -lerp(0, 2.2, red) * (1 - prot * 0.7);
      nrBands[3].gain.value = -lerp(0, 8, red) * (0.35 + nc.hiss * 0.65);

      // Broad band shaping only when the spectral denoise is not baked in.
      // Kept in step with the live chain so a save sounds like the preview.
      if (!(Engine.denoiseReady && Engine.buffer === srcBuffer)) {
        const amount = Math.max(0, Math.min(1, noiseAmount(s)));
        const prot = nc.voiceProtect;
        noiseHp.frequency.value = lerp(72, lerp(118, 84, prot), amount);
        noiseLp.frequency.value = lerp(17500, lerp(10000, 15500, prot), amount);
        hissShelf.frequency.value = lerp(6200, 9000, prot);
        hissShelf.gain.value = -lerp(0, lerp(6, 2, prot), amount * nc.hiss);
      }
    }

    if (s.bass && s.bass.enabled) {
      const drive = Math.max(-18, Math.min(18, s.bass.gainDb ?? 0));
      bassShelf.frequency.value = lerp(60, 200, s.bass.bassFreq ?? 0.35);
      bassShelf.gain.value = Math.max(
        -18,
        Math.min(18, lerp(-8, 10, s.bass.bass ?? 0.6) + drive * 0.9),
      );
      lowMid.gain.value = Math.max(
        -12,
        Math.min(12, lerp(-6, 6, s.bass.lowMid ?? 0.5) + drive * 0.35),
      );
    }
    if (s.treble && s.treble.enabled) {
      const drive = Math.max(-18, Math.min(18, s.treble.gainDb ?? 0));
      presence.gain.value = Math.max(
        -14,
        Math.min(14, lerp(-5, 8, s.treble.highMid ?? 0.5) + drive * 0.45),
      );
      air.gain.value = Math.max(
        -16,
        Math.min(16, lerp(-6, 7, s.treble.brilliance ?? 0.45) + drive * 0.85),
      );
    }

    let echoDryDuck = 1;
    if (s.echo && s.echo.enabled) {
      const time = s.echo.time ?? 0.55;
      const fb = s.echo.feedback ?? 0.55;
      const level = s.echo.level ?? 0.65;
      const send = dbToLin(s.echo.gainDb ?? 0);
      const delaySec = lerp(0.18, 0.95, time);
      echoDelay1.delayTime.value = delaySec;
      echoDelay2.delayTime.value = delaySec * 1.52;
      echoFeedback.gain.value = lerp(0.28, 0.78, fb);
      const wet = lerp(0.45, 1.15, level) * send;
      echoWet1.gain.value = wet;
      echoWet2.gain.value = wet * 0.72;
      echoTone.frequency.value = lerp(7000, 2800, fb);
      echoDryDuck = lerp(
        0.92,
        0.45,
        Math.min(1, level * Math.min(2.5, Math.max(0.05, send))),
      );
    }

    let revDryDuck = 1;
    if (s.reverb && s.reverb.enabled) {
      const size = clamp01(s.reverb.size ?? 0.4);
      const mix = clamp01(s.reverb.mix ?? 0.25);
      const decay = clamp01(s.reverb.decay ?? 0.45);
      const send = Math.max(0.05, Math.min(3.0, dbToLin(s.reverb.gainDb ?? 0)));
      const damping = clamp01(decay * 0.6 + (1 - size) * 0.25 + 0.1);

      revConvolver.buffer = buildReverbImpulse(offline, size, decay, damping);
      revPreDelay.delayTime.value = lerp(0.004, 0.085, size);
      revPreHp.frequency.value = lerp(100, 190, size * 0.6);
      revPreLp.frequency.value = lerp(11500, 4200, damping);
      revPostHp.frequency.value = lerp(80, 160, size * 0.6);
      revPostLp.frequency.value = lerp(10500, 3000, damping);
      revPostDip.gain.value = lerp(-2, -5.5, mix);

      const earlyBase = [0.011, 0.017, 0.029, 0.043];
      const earlyWeight = [1.0, 0.84, 0.69, 0.55];
      const earlyGain =
        lerp(0.14, 0.6, mix) * lerp(0.9, 1.3, size) * Math.min(2.0, send);
      revEarly.forEach((tap, i) => {
        tap.delay.delayTime.value = earlyBase[i] * lerp(0.8, 2.6, size);
        tap.gain.gain.value = earlyGain * earlyWeight[i];
      });

      revWet.gain.value =
        lerp(0.14, 1.9, Math.pow(mix, 0.85)) *
        lerp(0.88, 1.3, size) *
        Math.min(2.8, send);
      revDryDuck = lerp(
        1.0,
        0.28,
        Math.min(1, mix * Math.min(2.4, Math.max(0.1, send))),
      );
    } else {
      revWet.gain.value = 0;
      revEarly.forEach((tap) => {
        tap.gain.gain.value = 0;
      });
    }
    dry.gain.value = Math.min(echoDryDuck, revDryDuck);

    const m = s.master || {};
    master.gain.value = Math.max(0, Math.min(1.5, m.volume ?? 1));
    const compression = m.compression ?? 0.35;
    comp.threshold.value = lerp(-12, -28, compression);
    comp.ratio.value = lerp(1.4, 6, compression);
    comp.knee.value = lerp(20, 8, compression);
    comp.attack.value = 0.02;
    comp.release.value = 0.22;

    const src = offline.createBufferSource();
    // Browser resamples when OfflineAudioContext rate differs from buffer.
    src.buffer = srcBuffer;
    src.connect(input);
    src.start(0);
    return offline.startRendering();
  }
})();
