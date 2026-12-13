// =========================================================
// GESTOR DE RUEDAS QSO - Powered by EA5FAY
// =========================================================

const I18N = {
  es: {
help_btn: "Ayuda?",
help_title: "📖 MANUAL DE USO - GESTOR DE RUEDAS QSO",
close_btn: "Entendido / Cerrar",
reset_session: "🧹 NUEVA SESIÓN (LIMPIAR RUEDA)",

    app_title: "GESTOR DE RUEDAS QSO",
    qsy_title: "📡 CAMBIO DE FRECUENCIA (QSY)",
    freq_label: "Frecuencia (MHz)",
    mode_label: "Modo",
    cancel: "Cancelar",
    apply: "Aplicar QSY",

    lobby_desc: "Control visual de turnos en fonía en tiempo real",
    create_net: "Crear Nueva Rueda",
    btn_create: "👑 Crear y Tomar Control",
    claim_crown: "🙋 Reclamar Control",
    join_net: "Unirse a Rueda en Curso",
    btn_join: "📡 Entrar a la Rueda",
    local_hint: "Modo Local activo: prueba todas las funciones en tu PC antes de conectar Firebase.",
    control_station: "ESTACIÓN CONTROL:",
    turn_time: "TIEMPO DE TURNO",
    round: "RONDA",
    stations: "ESTACIONES",
    live_session: "SESIÓN EN VIVO",
    room_code: "CÓDIGO DE SALA:",
    share_link: "🔗 Copiar Enlace",
    transfer_crown: "👑 Ceder Control",
    select_new_admin: "Selecciona nueva estación control:",
    confirm: "Confirmar Traspaso",
    add_station_title: "AÑADIR ESTACIÓN A LA RUEDA (F1)",
    callsign: "Indicativo",
    name: "Nombre",
    btn_add: "⊕ AÑADIR A LA RUEDA (ENTER)",
    wheel_controls: "CONTROLES DE RUEDA Y TURNOS",
    next_turn: "→ PASAR TURNO (ESPACIO)",
    prev_turn: "← ANTERIOR",
    pause_timer: "⏸ PAUSAR RELOJ",
    resume_timer: "▶ REANUDAR RELOJ",
    rotation_dir: "Sentido de giro",
    cw: "↻ HORARIO",
    ccw: "↺ INVERTIR",
    random: "⇄ ALEATORIO",
    operations: "Operaciones sobre turno actual",
    mark_qrt: "💡 MARCAR / QUITAR QRT",
    remove_st: "🗑 QUITAR DE RUEDA",
    quick_stats: "ESTADÍSTICAS Y LOG",
    tx_badge: "EN EL AIRE / TX",
    next_badge: "SIGUIENTE",
    wait_badge: "ESPERANDO",
    qrt_badge: "QRT"
  },
  en: {
help_btn: "Help!",
help_title: "📖 USER MANUAL - QSO NET CONTROLLER",
close_btn: "Got it / Close",
reset_session: "🧹 NEW SESSION (CLEAR WHEEL)",

    app_title: "QSO NET CONTROLLER",
    qsy_title: "📡 FREQUENCY CHANGE (QSY)",
    freq_label: "Frequency (MHz)",
    mode_label: "Mode",
    cancel: "Cancel",
    apply: "Apply QSY",

    lobby_desc: "Real-time voice QSO net turn controller",
    create_net: "Create New Net",
    btn_create: "👑 Create & Take Control",
    claim_crown: "🙋 Claim Control",
    join_net: "Join Active Net",
    btn_join: "📡 Enter Net",
    local_hint: "Local Mode active: test all features on your PC before connecting Firebase.",
    control_station: "NET CONTROL:",
    turn_time: "TURN TIMER",
    round: "ROUND",
    stations: "STATIONS",
    live_session: "LIVE SESSION",
    room_code: "ROOM CODE:",
    share_link: "🔗 Copy Link",
    transfer_crown: "👑 Transfer Control",
    select_new_admin: "Select new Net Control station:",
    confirm: "Confirm Transfer",
    add_station_title: "ADD STATION TO WHEEL (F1)",
    callsign: "Callsign",
    name: "Name",
    btn_add: "⊕ ADD TO WHEEL (ENTER)",
    wheel_controls: "WHEEL & TURN CONTROLS",
    next_turn: "→ PASS TURN (SPACEBAR)",
    prev_turn: "← PREVIOUS",
    pause_timer: "⏸ PAUSE TIMER",
    resume_timer: "▶ RESUME TIMER",
    rotation_dir: "Rotation direction",
    cw: "↻ CLOCKWISE",
    ccw: "↺ REVERSE",
    random: "⇄ SHUFFLE",
    operations: "Current station actions",
    mark_qrt: "💡 TOGGLE QRT",
    remove_st: "🗑 REMOVE STATION",
    quick_stats: "STATS & LOGBOOK",
    tx_badge: "ON AIR / TX",
    next_badge: "NEXT UP",
    wait_badge: "WAITING",
    qrt_badge: "QRT"
  }
};

const FIREBASE_URL = "https://rueda-qso-ea5fay-default-rtdb.europe-west1.firebasedatabase.app";
let roomStream = null;


let state = {
  lang: 'es',
  roomCode: '',
  myCallsign: '',
  adminCallsign: '',
  freq: '7.095.00',
  mode: 'LSB',
  clockwise: true,
  round: 1,
  activeIndex: 0,
  timerSeconds: 0,
  turnStartTime: null,
  timerPaused: false,
  stations: []
};

let callbook = JSON.parse(localStorage.getItem('ea5fay_callbook') || '{}');

document.addEventListener('DOMContentLoaded', () => {
  startClocks();
  setupEvents();
  checkUrlParams();
});

function checkUrlParams() {
  const params = new URLSearchParams(window.location.search);
  const sala = params.get('sala') || sessionStorage.getItem('active_room');
  const savedCall = sessionStorage.getItem('active_call');

  if (sala) {
    document.getElementById('join-code').value = sala.toUpperCase();
    if (savedCall) {
      document.getElementById('join-callsign').value = savedCall;
      document.getElementById('btn-join-net').click();
    }
  }
}

function startClocks() {
  setInterval(() => {
    const now = new Date();
    document.getElementById('utc-clock').textContent = now.toISOString().substring(11, 19) + ' UTC';
    document.getElementById('local-clock').textContent = now.toTimeString().substring(0, 8) + ' LOCAL';

    if (state.stations.length > 0 && !state.timerPaused) {
      if (!state.turnStartTime) state.turnStartTime = Date.now() - (state.timerSeconds * 1000);
      state.timerSeconds = Math.floor((Date.now() - state.turnStartTime) / 1000);
      updateTimerDisplay();
    }
  }, 500);
}


function updateTimerDisplay() {
  const mins = String(Math.floor(state.timerSeconds / 60)).padStart(2, '0');
  const secs = String(state.timerSeconds % 60).padStart(2, '0');
  const el = document.getElementById('turn-timer');
  const ring = document.getElementById('timer-progress-circle');

  el.textContent = `${mins}:${secs}`;
  el.classList.remove('warn', 'danger');

  const maxSeconds = 180; // 3 minutos para completar el círculo
  const circumference = 590.6;
  const progress = Math.min(state.timerSeconds / maxSeconds, 1);
  if (ring) {
    ring.style.strokeDashoffset = circumference * (1 - progress);
    ring.style.stroke = '#38bdf8';
  }

  if (state.timerSeconds >= 300) {
    el.classList.add('danger');
    if (ring) ring.style.stroke = '#ef4444';
  } else if (state.timerSeconds >= 180) {
    el.classList.add('warn');
    if (ring) ring.style.stroke = '#f59e0b';
  }
}



function setupEvents() {
  document.getElementById('lang-es').onclick = () => setLanguage('es');
  document.getElementById('lang-en').onclick = () => setLanguage('en');

  document.getElementById('btn-create-net').onclick = () => {
    const call = document.getElementById('create-callsign').value.trim().toUpperCase() || 'EA5FAY';
    const name = document.getElementById('create-name').value.trim() || 'Control';
    const qth = document.getElementById('create-qth').value.trim() || 'QTH';
    const freq = document.getElementById('create-freq').value.trim() || '7.095.00';
    const mode = document.getElementById('create-mode').value;

    if (FIREBASE_URL.startsWith('http')) {
      fetch(`${FIREBASE_URL}/salas.json`)
        .then(r => r.json())
        .then(all => {
          if (!all) return;
          const limit = Date.now() - 86400000;
          Object.keys(all).forEach(k => {
            if (!all[k].lastUpdate || all[k].lastUpdate < limit) {
              fetch(`${FIREBASE_URL}/salas/${k}.json`, { method: 'DELETE' });
            }
          });
        }).catch(() => {});
    }


    state.roomCode = String(Math.floor(1000 + Math.random() * 9000));
    state.myCallsign = call;
    state.adminCallsign = call;
    state.freq = freq;
    state.mode = mode;
    state.stations = [{ callsign: call, name, qth, rst: '59', qrt: false, turns: 1 }];
    state.activeIndex = 0;
    state.round = 1;
    state.timerSeconds = 0;
    state.turnStartTime = Date.now();
    saveLocalState();
    enterRoom();
    subscribeToRoom(state.roomCode);
  };

      document.getElementById('btn-join-net').onclick = async () => {
    const code = document.getElementById('join-code').value.trim().toUpperCase();
    const call = document.getElementById('join-callsign').value.trim().toUpperCase() || 'SWL-' + Math.floor(10 + Math.random() * 89);
    if (!code) return;

    if (FIREBASE_URL && FIREBASE_URL.startsWith('http')) {
      try {
        const res = await fetch(`${FIREBASE_URL}/salas/${code}.json`);
        if (!res.ok) throw new Error('HTTP ' + res.status);
        const data = await res.json();

        if (data && data.stations) {
          state = { ...state, ...data, myCallsign: call };
          enterRoom();
          subscribeToRoom(code);
          return;
        } else {
          alert(`La sala ${code} no existe en Firebase.`);
          return;
        }
      } catch (err) {
        alert(`Error de conexión: ${err.message}. Prueba subiéndolo a GitHub o usando un servidor local.`);
        return;
      }
    }
  };


  document.getElementById('btn-claim-crown').onclick = () => {
    if (!state.roomCode || state.myCallsign.startsWith('SWL')) {
      alert(state.lang === 'es' ? 'Entra con tu indicativo para reclamar el control.' : 'Enter your callsign to claim control.');
      return;
    }
    const ok = confirm(state.lang === 'es'
      ? `¿Tomar el control de la rueda como ${state.myCallsign}?`
      : `Take net control as ${state.myCallsign}?`);
    if (ok) {
      state.adminCallsign = state.myCallsign;
      saveAndRender();
    }
  };


    document.getElementById('btn-back-lobby').onclick = () => {
    sessionStorage.removeItem('active_room');
    document.getElementById('lobby-modal').classList.remove('hidden');
  };


  document.getElementById('inp-call').addEventListener('input', (e) => {
    const c = e.target.value.trim().toUpperCase();
    if (callbook[c]) {
      document.getElementById('inp-name').value = callbook[c].name || '';
      document.getElementById('inp-qth').value = callbook[c].qth || '';
    }
  });

  document.getElementById('add-station-form').onsubmit = (e) => {
    e.preventDefault();
    if (!isAdmin()) return;

    const call = document.getElementById('inp-call').value.trim().toUpperCase();
    const name = document.getElementById('inp-name').value.trim() || '---';
    const qth = document.getElementById('inp-qth').value.trim() || '---';
    const rst = document.getElementById('inp-rst').value.trim() || '59';

    if (!call) return;
    if (state.stations.some(s => s.callsign === call)) {
      alert(state.lang === 'es' ? 'Ese indicativo ya está en la rueda.' : 'Callsign already in the wheel.');
      return;
    }

    state.stations.push({ callsign: call, name, qth, rst, qrt: false, turns: 0 });
    callbook[call] = { name, qth };
    localStorage.setItem('ea5fay_callbook', JSON.stringify(callbook));

    document.getElementById('inp-call').value = '';
    document.getElementById('inp-name').value = '';
    document.getElementById('inp-qth').value = '';
    document.getElementById('inp-rst').value = '59';

    saveAndRender();
  };

  document.getElementById('btn-next-turn').onclick = () => advanceTurn(1);
  document.getElementById('btn-prev-turn').onclick = () => advanceTurn(-1);

    document.getElementById('btn-pause-timer').onclick = () => {
    state.timerPaused = !state.timerPaused;
    if (!state.timerPaused) {
      state.turnStartTime = Date.now() - (state.timerSeconds * 1000);
    }
    updateTexts();
  };


  document.getElementById('btn-dir-cw').onclick = () => {
    state.clockwise = true;
    saveAndRender();
  };
  document.getElementById('btn-dir-ccw').onclick = () => {
    state.clockwise = !state.clockwise;
    saveAndRender();
  };
    document.getElementById('btn-shuffle').onclick = () => {
    if (!isAdmin() || state.stations.length < 2) return;
    const btn = document.getElementById('btn-shuffle');
    btn.classList.add('active-dir');
    setTimeout(() => btn.classList.remove('active-dir'), 350);

    const current = state.stations[state.activeIndex];
    const others = state.stations.filter((_, idx) => idx !== state.activeIndex);
    others.sort(() => Math.random() - 0.5);
    state.stations = [current, ...others];
    state.activeIndex = 0;
    saveAndRender();
  };


  document.getElementById('btn-toggle-qrt').onclick = () => {
    if (!isAdmin() || !state.stations.length) return;
    state.stations[state.activeIndex].qrt = !state.stations[state.activeIndex].qrt;
    saveAndRender();
  };

  document.getElementById('btn-remove-current').onclick = () => {
    if (!isAdmin() || state.stations.length <= 1) return;
    state.stations.splice(state.activeIndex, 1);
    if (state.activeIndex >= state.stations.length) state.activeIndex = 0;
    saveAndRender();
  };
  document.getElementById('btn-remove-current').onclick = () => {
    if (!isAdmin() || state.stations.length <= 1) return;
    state.stations.splice(state.activeIndex, 1);
    if (state.activeIndex >= state.stations.length) state.activeIndex = 0;
    saveAndRender();
  };

  document.getElementById('btn-reset-session').onclick = () => {
    if (!isAdmin()) return;
    const msg = state.lang === 'es'
      ? '¿Limpiar todos los participantes anteriores y empezar una sesión nueva desde Ronda 1?'
      : 'Clear all previous stations and start a fresh session from Round 1?';
    if (!confirm(msg)) return;

    const adminSt = state.stations.find(s => s.callsign === state.adminCallsign) || state.stations[0];
    state.stations = adminSt ? [{ ...adminSt, qrt: false, turns: 1 }] : [];
    state.activeIndex = 0;
    state.round = 1;
    state.timerSeconds = 0;
    state.turnStartTime = Date.now();
    updateTimerDisplay();
    saveAndRender();
  };


  document.getElementById('btn-copy-link').onclick = () => {
    const url = `${window.location.origin}${window.location.pathname}?sala=${state.roomCode}`;
    navigator.clipboard.writeText(url);
    alert((state.lang === 'es' ? 'Enlace copiado:\n' : 'Link copied:\n') + url);
  };

  document.getElementById('btn-transfer-crown').onclick = () => {
    const panel = document.getElementById('transfer-panel');
    panel.classList.toggle('hidden');
    const sel = document.getElementById('select-admin-target');
    sel.innerHTML = '';
    state.stations.forEach(st => {
      if (st.callsign !== state.adminCallsign) {
        const opt = document.createElement('option');
        opt.value = st.callsign;
        opt.textContent = `${st.callsign} (${st.name})`;
        sel.appendChild(opt);
      }
    });
  };

  document.getElementById('btn-confirm-transfer').onclick = () => {
    const target = document.getElementById('select-admin-target').value;
    if (target) {
      state.adminCallsign = target;
      document.getElementById('transfer-panel').classList.add('hidden');
      saveAndRender();
    }
  };

  document.getElementById('btn-export-adif').onclick = exportADIF;
  document.getElementById('btn-export-csv').onclick = exportCSV;

  document.addEventListener('keydown', (e) => {
    if (!document.getElementById('lobby-modal').classList.contains('hidden')) return;

    if (e.key === 'F1') {
      e.preventDefault();
      document.getElementById('inp-call').focus();
    }
    if (e.code === 'Space' && document.activeElement.tagName !== 'INPUT' && document.activeElement.tagName !== 'SELECT') {
      e.preventDefault();
      advanceTurn(1);
    }
  });
}


function isAdmin() {
  return state.myCallsign === state.adminCallsign;
}

function enterRoom() {
  sessionStorage.setItem('active_room', state.roomCode);
  sessionStorage.setItem('active_call', state.myCallsign);

  document.getElementById('lobby-modal').classList.add('hidden');
  document.getElementById('display-room-code').textContent = state.roomCode;
  document.getElementById('display-freq').textContent = state.freq;
  document.getElementById('display-mode').textContent = state.mode;
  document.getElementById('display-mode-badge').textContent = state.mode;
  document.getElementById('display-band').textContent = detectBand(state.freq);
  renderWheel();
}


function advanceTurn(step) {
  if (!isAdmin() || state.stations.length === 0) return;
  const total = state.stations.length;
  const dir = step;

  let nextIdx = state.activeIndex;
  for (let i = 0; i < total; i++) {
    nextIdx = (nextIdx + dir + total) % total;
    if (nextIdx === 0 && step > 0) state.round++;
    if (!state.stations[nextIdx].qrt) break;
  }

  state.activeIndex = nextIdx;
  state.stations[state.activeIndex].turns = (state.stations[state.activeIndex].turns || 0) + 1;
  state.timerSeconds = 0;
 state.turnStartTime = Date.now();
  updateTimerDisplay();
  saveAndRender();
}

function renderWheel() {
  const layer = document.getElementById('stations-layer');
  layer.innerHTML = '';

  const total = state.stations.length;
  const arena = document.querySelector('.wheel-arena');
  const isMobile = window.innerWidth <= 850;
  const margin = isMobile ? 74 : 58;
  const minR = isMobile ? 115 : 220;
  const radius = Math.max(minR, Math.min(arena.clientHeight, arena.clientWidth) / 2 - margin);
  document.getElementById('wheel-container').style.setProperty('--ring-r', `${radius}px`);


  document.getElementById('header-admin').textContent = `👑 ${state.adminCallsign}`;
  document.getElementById('round-num').textContent = state.round;
  document.getElementById('station-count').textContent = total;
  document.getElementById('stat-total').textContent = total;
  document.getElementById('stat-active').textContent = state.stations.filter(s => !s.qrt).length;

  const dirBadge = document.getElementById('direction-badge');
  const orbitSvg = document.getElementById('orbit-arrows');
  const btnCw = document.getElementById('btn-dir-cw');
  const btnCcw = document.getElementById('btn-dir-ccw');

  if (state.clockwise) {
    dirBadge.textContent = state.lang === 'es' ? '↻ HORARIO' : '↻ CLOCKWISE';
    if (orbitSvg) orbitSvg.classList.remove('ccw');
    btnCw.classList.add('active-dir');
    btnCcw.classList.remove('active-dir');
  } else {
    dirBadge.textContent = state.lang === 'es' ? '↺ ANTIHORARIO' : '↺ COUNTER-CW';
    if (orbitSvg) orbitSvg.classList.add('ccw');
    btnCcw.classList.add('active-dir');
    btnCw.classList.remove('active-dir');
  }

    document.getElementById('btn-transfer-crown').classList.toggle('hidden', !isAdmin());
  document.getElementById('btn-claim-crown').classList.toggle('hidden', isAdmin());

  if (isAdmin()) {
    document.body.classList.remove('read-only-mode');
  } else {
    document.body.classList.add('read-only-mode');
  }


  let autoScale = 1;
  if (total >= 7 && total <= 9) autoScale = 0.86;
  else if (total >= 10 && total <= 13) autoScale = 0.74;
  else if (total >= 14) autoScale = 0.64;
  if (isMobile) autoScale = Math.min(autoScale, 0.62);

  const nextIdx = total > 1 ? (state.activeIndex + 1) % total : -1;

  state.stations.forEach((st, idx) => {
    let relPos = (state.activeIndex - idx + total) % total;
    if (!state.clockwise) relPos = (idx - state.activeIndex + total) % total;

    const angleDeg = -90 + (360 / total) * relPos;
    const angleRad = (angleDeg * Math.PI) / 180;

    const x = Math.cos(angleRad) * radius;
    const y = Math.sin(angleRad) * radius;

    const card = document.createElement('div');
    card.className = 'station-node';
    if (idx === state.activeIndex) card.classList.add('active-tx');
    else if (idx === nextIdx && !st.qrt) card.classList.add('next-up');
    if (st.qrt) card.classList.add('is-qrt');

    const tx = `calc(-50% + ${x.toFixed(1)}px)`;
    const ty = `calc(-50% + ${y.toFixed(1)}px)`;
    card.style.setProperty('--tx', tx);
    card.style.setProperty('--ty', ty);
        card.style.transform = `translate(${tx}, ${ty}) scale(${idx === state.activeIndex ? (isMobile ? 0.68 : 1.06) : autoScale})`;


    const t = I18N[state.lang];
    let badgeHtml = `<span class="badge-wait">${t.wait_badge}</span>`;
    if (st.qrt) badgeHtml = `<span class="badge-qrt">${t.qrt_badge}</span>`;
    else if (idx === state.activeIndex) badgeHtml = `<span class="badge-tx">${t.tx_badge}</span>`;
    else if (idx === nextIdx) badgeHtml = `<span class="badge-next">${t.next_badge}</span>`;

    const crown = st.callsign === state.adminCallsign ? '👑 ' : '';

    card.innerHTML = `
      <div class="node-top">
        <span class="node-call">${crown}${st.callsign}</span>
        ${badgeHtml}
      </div>
      <div class="node-sub">${st.name} · ${st.qth}</div>
      <div class="node-bottom">
        <span class="rst-pill">RST ${st.rst}</span>
        <span>#${idx + 1} · V:${st.turns || 0}</span>
      </div>
    `;

    card.ondblclick = () => {
      if (!isAdmin()) return;
      state.activeIndex = idx;
      state.timerSeconds = 0;
  state.turnStartTime = Date.now();
      updateTimerDisplay();
      saveAndRender();
    };

    layer.appendChild(card);
  });
}

function saveLocalState() {
  if (!state.roomCode) return;
  localStorage.setItem('qso_room_' + state.roomCode, JSON.stringify(state));

  if (FIREBASE_URL.startsWith('http')) {
    const payload = { ...state };
 payload.lastUpdate = Date.now();
    delete payload.myCallsign; // Cada usuario conserva su propio indicativo local
    delete payload.lang;       // Cada usuario conserva su propio idioma
    fetch(`${FIREBASE_URL}/salas/${state.roomCode}.json`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload)
    }).catch(e => console.error('Error guardando en Firebase:', e));
  }
}

function subscribeToRoom(code) {
  if (!FIREBASE_URL.startsWith('http')) return;
  if (roomStream) roomStream.close();

  const badge = document.getElementById('conn-badge');
  badge.textContent = 'EN VIVO';

  roomStream = new EventSource(`${FIREBASE_URL}/salas/${code}.json`);
  roomStream.addEventListener('put', (e) => {
    const msg = JSON.parse(e.data);
    if (msg.data && msg.data.stations) {
      const myCall = state.myCallsign;
      const myLang = state.lang;
      state = { ...msg.data, myCallsign: myCall, lang: myLang };
      enterRoom();
    }
  });
}

function saveAndRender() {
  saveLocalState();
  renderWheel();
}

function setLanguage(lang) {
  state.lang = lang;
  document.getElementById('lang-es').classList.toggle('active', lang === 'es');
  document.getElementById('lang-en').classList.toggle('active', lang === 'en');
  updateTexts();
  renderWheel();
}

function updateTexts() {
  const dict = I18N[state.lang];
  document.querySelectorAll('[data-i18n]').forEach(el => {
    const key = el.getAttribute('data-i18n');
    if (dict[key]) el.textContent = dict[key];
  });
  document.getElementById('btn-pause-timer').textContent = state.timerPaused ? dict.resume_timer : dict.pause_timer;
}

function exportADIF() {
  const now = new Date();
  const dateStr = now.toISOString().slice(0, 10).replace(/-/g, '');
  const timeStr = now.toISOString().slice(11, 16).replace(':', '');

  let adi = `ADIF Export from Gestor Ruedas QSO - Powered by EA5FAY\n<EOH>\n\n`;
  state.stations.forEach(st => {
    if (st.callsign === state.myCallsign) return;
    adi += `<CALL:${st.callsign.length}>${st.callsign} `;
    adi += `<QSO_DATE:8>${dateStr} <TIME_ON:4>${timeStr} `;
    adi += `<BAND:3>${detectBand(state.freq).toUpperCase()} <MODE:${state.mode.length}>${state.mode} `;
    adi += `<RST_SENT:${st.rst.length}>${st.rst} <RST_RCVD:${st.rst.length}>${st.rst} `;
    adi += `<NAME:${st.name.length}>${st.name} <QTH:${st.qth.length}>${st.qth} <EOR>\n`;
  });

  downloadFile(`Rueda_${state.roomCode}_${dateStr}.adi`, adi);
}

function exportCSV() {
  let csv = 'Indicativo,Nombre,QTH,RST,Vueltas,Estado\n';
  state.stations.forEach(st => {
    csv += `${st.callsign},"${st.name}","${st.qth}",${st.rst},${st.turns},${st.qrt ? 'QRT' : 'ACTIVO'}\n`;
  });
  downloadFile(`Rueda_${state.roomCode}.csv`, csv);
}

function downloadFile(filename, content) {
  const blob = new Blob([content], { type: 'text/plain;charset=utf-8' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = filename;
  a.click();
}

function detectBand(freqStr) {
  let clean = String(freqStr).replace(/,/g, '.').trim();
  const parts = clean.split('.');
  if (parts.length > 2) clean = parts[0] + '.' + parts.slice(1).join('');
  let mhz = parseFloat(clean);
  if (isNaN(mhz)) return 'HF';
  if (mhz > 1000) mhz = mhz / 1000;

  if (mhz >= 1.8 && mhz <= 2.0) return '160m';
  if (mhz >= 3.5 && mhz <= 4.0) return '80m';
  if (mhz >= 5.3 && mhz <= 5.45) return '60m';
  if (mhz >= 7.0 && mhz <= 7.3) return '40m';
  if (mhz >= 10.1 && mhz <= 10.15) return '30m';
  if (mhz >= 14.0 && mhz <= 14.35) return '20m';
  if (mhz >= 18.068 && mhz <= 18.168) return '17m';
  if (mhz >= 21.0 && mhz <= 21.45) return '15m';
  if (mhz >= 24.89 && mhz <= 24.99) return '12m';
  if (mhz >= 28.0 && mhz <= 29.7) return '10m';
  if (mhz >= 50.0 && mhz <= 54.0) return '6m';
  if (mhz >= 144.0 && mhz <= 148.0) return '2m';
  if (mhz >= 430.0 && mhz <= 440.0) return '70cm';
  return 'HF';
}


document.querySelector('.rig-display').style.cursor = 'pointer';
document.querySelector('.rig-display').title = 'Clic para cambiar frecuencia / modo (QSY)';

document.querySelector('.rig-display').onclick = () => {
  if (!isAdmin()) return;
  const modal = document.getElementById('qsy-modal');
  const inpFreq = document.getElementById('qsy-freq-input');
  const selMode = document.getElementById('qsy-mode-select');
  inpFreq.value = state.freq;
  selMode.value = state.mode;
  modal.classList.remove('hidden');
  inpFreq.focus();
  inpFreq.select();
};

document.getElementById('btn-qsy-cancel').onclick = () => {
  document.getElementById('qsy-modal').classList.add('hidden');
};

document.getElementById('qsy-form').onsubmit = (e) => {
  e.preventDefault();
  const newFreq = document.getElementById('qsy-freq-input').value.trim();
  const newMode = document.getElementById('qsy-mode-select').value;
  if (newFreq) {
    state.freq = newFreq;
    state.mode = newMode;
    document.getElementById('display-freq').textContent = state.freq;
    document.getElementById('display-mode').textContent = state.mode;
    document.getElementById('display-mode-badge').textContent = state.mode;
    document.getElementById('display-band').textContent = detectBand(state.freq);
    saveLocalState();
  }
  document.getElementById('qsy-modal').classList.add('hidden');
};

document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape' && !document.getElementById('qsy-modal').classList.contains('hidden')) {
    document.getElementById('qsy-modal').classList.add('hidden');
  }
});

document.getElementById('qsy-freq-input').addEventListener('input', (e) => {
  let val = parseFloat(e.target.value.replace(/,/g, '.'));
  if (val > 1000) val /= 1000;
  if (!isNaN(val) && val > 0) {
    document.getElementById('qsy-mode-select').value = val < 10 ? 'LSB' : 'USB';
  }
});

const MANUAL_HTML = {
  es: `
    <p><strong style="color:#38bdf8;">1. Crear o Unirse a una Rueda:</strong> Al iniciar, la Estación Control crea la sala (recibiendo la corona dorada 👑) y obtiene un código de 4 dígitos. El resto de participantes entran solo con ese código para ver la rueda girar en tiempo real sin instalar nada. Si recargas la página (F5), volverás a entrar automáticamente en tu sitio.</p>
    <p><strong style="color:#38bdf8;">2. Gestión de Turnos (Triángulo a las 12:00):</strong> La estación situada bajo el triángulo rojo tiene el cambio activo (TX). Pulsa <strong>Espacio</strong> (o el botón verde) para pasar el turno al siguiente corresponsal.</p>
    <p><strong style="color:#38bdf8;">3. Dar paso urgente / Despedida (Doble Clic):</strong> Si un participante necesita intervenir fuera de turno para despedirse (QRT) o dar un aviso, haz <strong>doble clic sobre su tarjeta</strong> y la rueda girará para colocarlo bajo el triángulo rojo al instante.</p>
    <p><strong style="color:#38bdf8;">4. Simbología del Reloj Central:</strong> Muestra el tiempo de intervención actual, el número de ronda y las estaciones activas. Su anillo exterior se llena en <strong>azul</strong> hasta los 3 minutos, cambia a <strong>ámbar</strong> a partir de los 3 minutos como aviso y a <strong>rojo</strong> a los 5 minutos. Las dos flechas curvas exteriores indican el sentido de rotación activo.</p>
    <p><strong style="color:#38bdf8;">5. Sentido de Giro y Aleatorio:</strong> Usa <strong>↻ Horario</strong> o <strong>↺ Invertir</strong> para cambiar el sentido visual de giro de las fichas y de las flechas del reloj. El botón <strong>⇄ Aleatorio</strong> mezcla al azar el orden de los corresponsales en espera manteniendo en antena al que está hablando.</p>
    <p><strong style="color:#38bdf8;">6. Atajos de Teclado y QSY:</strong> Pulsa <strong>F1</strong> para escribir rápido un nuevo indicativo y <strong>Enter</strong> para añadirlo. Haz clic sobre la <strong>frecuencia</strong> en la barra superior para cambiar frecuencia y modo en un solo paso.</p>
    <p><strong style="color:#38bdf8;">7. Traspaso de Control (👑) y Ruedas Diarias:</strong> Pulsa <em>Ceder Control</em> para pasar la corona a otro colega (o <em>Reclamar Control</em> si el administrador cae). Si reutilizas la misma sala otro día, pulsa <strong>🧹 Nueva Sesión</strong> para limpiar las fichas anteriores y reiniciar los logs.</p>
    <p><strong style="color:#38bdf8;">8. Exportación de Log (ADIF / CSV):</strong> Cada participante puede descargar su propio registro en formato <strong>ADIF (.adi)</strong> o <strong>CSV</strong> en cualquier momento directamente en su navegador.</p>
  `,
  en: `
    <p><strong style="color:#38bdf8;">1. Create or Join a Net:</strong> Net Control creates a room (receiving the golden crown 👑) and gets a 4-digit room code. Other participants enter using that code to follow the wheel live with zero installation. Reloading the page (F5) automatically reconnects you to your room.</p>
    <p><strong style="color:#38bdf8;">2. Turn Management (12:00 Triangle):</strong> The station under the red top triangle is currently transmitting (TX). Press <strong>Spacebar</strong> (or the green button) to pass the turn to the next station.</p>
    <p><strong style="color:#38bdf8;">3. Priority Break / Quick QRT (Double Click):</strong> If a station needs to break in out of turn to say goodbye (QRT) or make an announcement, <strong>double-click directly on their card</strong> to rotate them under the top red triangle immediately.</p>
    <p><strong style="color:#38bdf8;">4. Center Clock Symbology:</strong> Displays current turn duration, round number, and active stations. Its outer progress ring fills in <strong>blue</strong> up to 3 minutes, turns <strong>amber</strong> at 3 minutes as a courtesy alert, and <strong>red</strong> at 5 minutes. The two curved outer arrows show the active rotation direction.</p>
    <p><strong style="color:#38bdf8;">5. Rotation Direction & Shuffle:</strong> Use <strong>↻ Clockwise</strong> or <strong>↺ Reverse</strong> to flip the visual rotation of the wheel and clock arrows. The <strong>⇄ Shuffle</strong> button randomly reorders waiting stations while keeping the active speaker on air.</p>
    <p><strong style="color:#38bdf8;">6. Keyboard Shortcuts & QSY:</strong> Press <strong>F1</strong> to focus the Callsign box and <strong>Enter</strong> to add them. Click the <strong>frequency readout</strong> in the top bar to change frequency and mode in one step.</p>
    <p><strong style="color:#38bdf8;">7. Transfer Control (👑) & Daily Nets:</strong> Click <em>Transfer Control</em> to pass the crown to another operator (or <em>Claim Control</em> if the admin disconnects). If reusing the same room on another day, click <strong>🧹 New Session</strong> to clear previous cards and reset logs.</p>
    <p><strong style="color:#38bdf8;">8. Logbook Export (ADIF / CSV):</strong> Any participant can download their own session log as an <strong>ADIF (.adi)</strong> or <strong>CSV</strong> file anytime directly in their browser.</p>
  `
};

document.getElementById('btn-open-help').onclick = () => {
  document.getElementById('help-content').innerHTML = MANUAL_HTML[state.lang] || MANUAL_HTML.es;
  document.getElementById('help-modal').classList.remove('hidden');
};

document.getElementById('btn-close-help').onclick = () => {
  document.getElementById('help-modal').classList.add('hidden');
};

document.getElementById('btn-close-help-bottom').onclick = () => {
  document.getElementById('help-modal').classList.add('hidden');
};


window.addEventListener('resize', renderWheel);



