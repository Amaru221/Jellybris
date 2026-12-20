/* Local visual preview for the Jellybris achievements system.
   Data comes from catalog.js, generated from lib/data/achievements_catalog.dart. */

const ACH = window.ACHIEVEMENTS || [];

const RARITY = {
  common: { label: 'Común', color: '#9FA8B2', dark: '#5C6670', shape: 'circle' },
  uncommon: { label: 'Poco común', color: '#4CAF7A', dark: '#1E6B47', shape: 'bevel' },
  rare: { label: 'Raro', color: '#4A90E2', dark: '#1E4E8C', shape: 'octagon' },
  epic: { label: 'Épico', color: '#9C6ADE', dark: '#5A2D8C', shape: 'shield' },
  legendary: { label: 'Legendario', color: '#FFB300', dark: '#8A5A00', shape: 'laurel' },
};

let _uid = 0;
function nextUid() { return ++_uid; }
function esc(text) {
  return String(text ?? '')
    .replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}
function defById(id) { return ACH.find((d) => d.id === id); }
function rarityOf(def) { return RARITY[def.rarity] || RARITY.common; }

function shapeMarkup(rarity, locked) {
  return RARITY[rarity].shape;
}

/* Frame dispatcher: classic or one of the experimental preview concepts. */
function frameSvg(rarity, locked, concept = null) {
  const chosen = concept || window.currentFrameConcept || 'classic';
  return window.buildFrameSvg(chosen, rarity, locked);
}

function mix(hex1, hex2, t) {
  const c1 = hex1.replace('#', ''), c2 = hex2.replace('#', '');
  const p = (c, i) => parseInt(c.slice(i, i + 2), 16);
  const v = [0, 2, 4].map((i) => Math.round(p(c1, i) * (1 - t) + p(c2, i) * t));
  return '#' + v.map((n) => n.toString(16).padStart(2, '0')).join('');
}
function sparkle(x, y, r, color) {
  const p = [
    [x, y - r], [x + r * .2, y - r * .2], [x + r, y], [x + r * .2, y + r * .2],
    [x, y + r], [x - r * .2, y + r * .2], [x - r, y], [x - r * .2, y - r * .2],
  ].map((pt) => pt.map((n) => n.toFixed(2)).join(',')).join(' ');
  return `<polygon points="${p}" fill="${color}" stroke="none" />`;
}
function gem(x, y, r, color) {
  return `<polygon points="${x},${y - r} ${x + r * .7},${y} ${x},${y + r} ${x - r * .7},${y}" fill="${color}" stroke="none" />`;
}

function badgeHTML(def, { rarity, unlocked, size = 92, concept = null }) {
  const R = RARITY[rarity] || RARITY.common;
  const chosen = concept || window.currentFrameConcept || 'classic';
  const shape = shapeMarkup(rarity, !unlocked);
  const glow = unlocked && (rarity === 'epic' || rarity === 'legendary' || chosen !== 'classic');
  const fx = window.buildFrameFx(chosen, rarity, unlocked, size);
  const art = def.icon
    ? `<img src="${def.icon}" alt="" loading="lazy" onerror="this.style.display='none';this.parentElement.innerHTML='<div class=&quot;badge-placeholder&quot;>??</div>'" />`
    : `<div class="badge-placeholder">??</div>`;
  return `<div class="badge ${unlocked ? '' : 'locked'}" data-rarity="${rarity}" data-frame="${chosen}"
      style="width:${size}px;height:${size}px;--tier:${R.color};${glow ? `filter:drop-shadow(0 0 ${size * .065}px ${R.color}88);` : ''}">
    <div class="badge-art shape-${shape}">${art}</div>
    ${fx}
    ${frameSvg(rarity, !unlocked, chosen)}
    ${unlocked ? '' : '<div class="badge-lock">??</div>'}
  </div>`;
}

/* Builds the runtime state of a card from a metric value. */
function buildState(def, value = 0, forceUnlocked = false) {
  const phases = def.phases;
  const lastTarget = phases[phases.length - 1].target;
  let v = Number(value) || 0;
  if (forceUnlocked) v = Math.max(v, lastTarget);
  let completed = 0;
  for (const p of phases) if (v >= p.target) completed += 1;
  const unlocked = completed >= phases.length;
  const activeIndex = unlocked ? phases.length - 1 : completed;
  const activePhase = phases[activeIndex];
  const counterValue = Math.min(v, activePhase.target);
  return {
    def, value: v, completedPhases: completed, activeIndex, unlocked, activePhase,
    rarity: activePhase.rarity,
    counterValue: Math.floor(counterValue),
    counterTarget: activePhase.target,
    fraction: Math.max(0, Math.min(1, v / activePhase.target)),
  };
}

function renderCard(def, state) {
  const R = RARITY[state.rarity];
  const { unlocked, completedPhases, activeIndex } = state;
  let phasesHtml = '';
  if (def.phases.length > 1) {
    const parts = [];
    def.phases.forEach((p, i) => {
      if (i > 0) {
        const doneLine = i <= completedPhases;
        parts.push(`<div class="phase-line ${doneLine ? 'done' : ''}" style="color:${RARITY[p.rarity].color}"></div>`);
      }
      const done = i < completedPhases;
      const active = i === activeIndex;
      const locked = !done && !active;
      const cls = done ? 'done' : active ? 'active' : 'locked';
      const icon = done ? '✓' : locked ? '🔒' : '★';
      parts.push(`<div class="phase-slot ${cls} rarity-${p.rarity}" title="Fase ${i + 1}: ${p.target} · ${RARITY[p.rarity].label}">${icon}</div>`);
    });
    phasesHtml = `<div class="phase-track">${parts.join('')}</div>`;
  }
  return `<article class="ach-card ${unlocked ? 'unlocked' : 'locked'}" data-id="${def.id}">
    <div class="ach-top">
      ${badgeHTML(def, { rarity: state.rarity, unlocked, size: 92 })}
      <div class="ach-info">
        <div class="ach-title">${esc(def.title)}</div>
        <div class="ach-desc">${esc(def.description)}</div>
        <div class="chips">
          <span class="chip rarity rarity-${state.rarity}">${R.label.toUpperCase()}</span>
          ${def.phases.length > 1 ? `<span class="chip">Fase ${activeIndex + 1}/${def.phases.length}</span>` : ''}
        </div>
      </div>
    </div>
    ${phasesHtml}
    <div class="progress-row">
      <div class="bar"><i style="width:${(state.fraction * 100).toFixed(1)}%;background:${R.color}"></i></div>
      <span class="counter" style="${unlocked ? `color:${R.color};` : ''}">${state.counterValue} de ${state.counterTarget}</span>
    </div>
  </article>`;
}

function summaryHTML(title, unlockedCount, total, subtitle = '', syncLabel = 'Sincronizado') {
  const pct = total ? (unlockedCount / total * 100) : 0;
  return `<section class="summary-card">
    <div class="summary-head">
      <span style="font-size:20px">🏆</span>
      <h2>${esc(title)}</h2>
      <span class="sync-chip">☁ ${esc(syncLabel)}</span>
    </div>
    <div class="bar" style="margin-top:10px"><i style="width:${pct.toFixed(1)}%"></i></div>
    <p class="hint"><strong>${unlockedCount} de ${total} logros</strong>${subtitle ? ' · ' + esc(subtitle) : ''}</p>
  </section>`;
}

/* Deterministic demo data for the "Parcial" scene. */
const UNLOCKED_DEMO = new Set([
  'racha-7-dias', 'racha-30-dias', 'libros-1', 'libros-5', 'libros-12',
  'paginas-1000', 'tiempo-8h', 'buho-nocturno', 'tarde-lluvia', 'domingo-manta',
  'sin-pestanear', 'oido-atento', 'vineta-vineta', 'fuera-de-zona', 'etiquetador',
  'cazador-pendientes', 'resurreccion', 'caos-controlado', 'aniversario', 'tts-uso',
]);
const PARTIAL_DEMO = {
  'racha-45-dias': 32,
  'racha-60-dias': 32,
  'libros-25': 14,
  'paginas-5000': 3200,
  'tiempo-24h': 13 * 3600,
  'critico-bolsillo': 2,
  'notas-creadas': 3,
  'diccionario-buscas': 2,
  'wikipedia-buscas': 7,
  'citas-25': 11,
  'velocidad-crucero': 38,
  'sprint-literario': 64,
  'relojero': 12,
  'pasaporte-literario': 3,
  'no-ficcion-poder': 2,
  'minimalista': 4,
};

function sceneStates(mode) {
  return ACH.map((def) => {
    if (mode === 'all') return buildState(def, def.phases[def.phases.length - 1].target, true);
    if (mode === 'locked') return buildState(def, 0);
    const lastTarget = def.phases[def.phases.length - 1].target;
    if (UNLOCKED_DEMO.has(def.id)) return buildState(def, lastTarget, true);
    if (Object.prototype.hasOwnProperty.call(PARTIAL_DEMO, def.id)) {
      return buildState(def, PARTIAL_DEMO[def.id]);
    }
    return buildState(def, 0);
  });
}

function gridScene(mode) {
  const states = sceneStates(mode);
  const unlockedCount = states.filter((s) => s.unlocked).length;
  const title = mode === 'all' ? 'Todos los logros desbloqueados'
    : mode === 'locked' ? 'Todos los logros bloqueados'
    : 'Vista parcial (desbloqueados, en progreso y bloqueados)';
  const subtitle = mode === 'locked'
    ? 'Escala de grises, opacidad reducida y contorno punteado'
    : mode === 'partial'
      ? 'Observa contadores, barras y fases futuras bloqueadas'
      : 'Todos los medallones a color con su marco de rareza';
  return `${summaryHTML(title, unlockedCount, states.length, subtitle)}
    <div class="grid">${states.map((s) => renderCard(s.def, s)).join('')}</div>`;
}

/* Popup scene */
const POPUP_OPTIONS = [
  { key: 'common', label: 'Común', defId: 'racha-2-dias', forcedValue: null },
  { key: 'uncommon', label: 'Poco común', defId: 'racha-7-dias', forcedValue: null },
  { key: 'rare', label: 'Raro', defId: 'racha-30-dias', forcedValue: null },
  { key: 'epic', label: 'Épico', defId: 'racha-90-dias', forcedValue: null },
  { key: 'legendary', label: 'Legendario', defId: 'racha-365-dias', forcedValue: null },
  { key: 'phase2', label: 'Fase 2 de 5', defId: 'notas-creadas', forcedValue: 3 },
  { key: 'phase3', label: 'Fase 3 de 5', defId: 'notas-creadas', forcedValue: 10 },
  { key: 'notesdone', label: 'Notas completada', defId: 'notas-creadas', forcedValue: 50 },
];
let popupOptionIndex = 2; // Raro by default

function popupEventFor(option) {
  const def = defById(option.defId);
  if (option.forcedValue == null) {
    const target = def.phases[def.phases.length - 1].target;
    return {
      def, rarity: def.rarity, isFinal: true, phaseIndex: def.phases.length - 1,
      counter: `${target} de ${target}`, title: '¡Logro desbloqueado!', desc: def.description,
    };
  }
  const state = buildState(def, option.forcedValue);
  const isFinal = state.unlocked;
  const phase = def.phases[state.activeIndex];
  return {
    def, rarity: state.rarity, isFinal, phaseIndex: state.activeIndex,
    counter: `${Math.floor(Math.min(option.forcedValue, phase.target))} de ${phase.target}`,
    title: isFinal ? '¡Logro desbloqueado!' : `¡Fase ${state.activeIndex + 1} de ${def.phases.length} desbloqueada!`,
    desc: isFinal ? def.description : `${def.title}: ${def.description} (${Math.min(option.forcedValue, phase.target)} de ${phase.target})`,
  };
}

function confettiHTML(color) {
  const colors = [color, mix(color, '#ffffff', 0.6), '#ffffff', mix(color, '#000000', 0.15)];
  const pieces = [];
  let seed = 42;
  const rand = () => { seed = (seed * 1664525 + 1013904223) % 4294967296; return seed / 4294967296; };
  for (let i = 0; i < 28; i++) {
    const angle = rand() * Math.PI * 2;
    const dist = 45 + rand() * 150;
    const x = Math.cos(angle) * dist;
    const y = Math.sin(angle) * dist * 0.55;
    const r = -180 + rand() * 360;
    const d = (rand() * 0.12).toFixed(2);
    const c = colors[i % colors.length];
    pieces.push(`<span class="confetti-piece" style="--x:${x.toFixed(1)}px;--y:${y.toFixed(1)}px;--r:${r.toFixed(0)}deg;--d:${d}s;--c:${c};width:${(4 + rand() * 4).toFixed(1)}px;height:${(3 + rand() * 3).toFixed(1)}px"></span>`);
  }
  return pieces.join('');
}

function popupScene() {
  const option = POPUP_OPTIONS[popupOptionIndex];
  const event = popupEventFor(option);
  const R = RARITY[event.rarity];
  const unlockedDef = event.def;
  const badgeRarity = event.rarity;
  const unlocked = event.isFinal;
  const buttonHtml = POPUP_OPTIONS.map((o, i) =>
    `<button data-popup-option="${i}" class="${i === popupOptionIndex ? 'active' : ''}" style="${i === popupOptionIndex ? `border-color:${RARITY[popupEventFor(o).rarity].color};color:${RARITY[popupEventFor(o).rarity].color};` : ''}">${esc(o.label)}</button>`
  ).join('');
  return `<div class="popup-scene">
    <div class="fake-reader">
      <p>… y entonces cerró el libro, apagó la lámpara y volvió a la biblioteca. La sesión de lectura había terminado, pero algo nuevo esperaba al otro lado.</p>
      <p>Mientras tanto, el lector se cerraba y la app volvía a la pantalla anterior…</p>
    </div>
    <div class="popup-stage">
      <div class="confetti-layer" id="confettiLayer">${confettiHTML(R.color)}</div>
      <div class="celebration" id="celebrationCard" style="--tier:${R.color}">
        <span class="cel-queue">1 de 1</span>
        ${badgeHTML(unlockedDef, { rarity: badgeRarity, unlocked, size: 78 })}
        <div class="cel-text">
          <div class="cel-kicker">${esc(event.title)}</div>
          <div class="cel-title">${esc(unlockedDef.title)}</div>
          <div class="cel-desc">${esc(event.desc)}</div>
          <div class="cel-rarity">${R.label.toUpperCase()} · ${esc(event.counter)}</div>
        </div>
      </div>
    </div>
    <div class="popup-controls">
      ${buttonHtml}
      <button id="replayPopup" style="border-color:var(--accent);color:var(--accent)">↻ Reproducir de nuevo</button>
    </div>
  </div>`;
}

/* Stats + showcase scene */
function showcaseSlotHTML(def, state, pinned = false) {
  const R = RARITY[state.rarity];
  return `<div class="showcase-slot" title="${esc(def.title)}">
    ${badgeHTML(def, { rarity: state.rarity, unlocked: state.unlocked, size: 64 })}
    <div class="slot-title">${esc(def.title)}</div>
    <div class="slot-count" style="color:${state.unlocked ? R.color : 'var(--muted)'}">${state.counterValue} de ${state.counterTarget}</div>
    ${pinned ? '<div style="font-size:10px;color:var(--muted)">📌 Fijado</div>' : ''}
  </div>`;
}
function showcaseEmptyHTML() {
  return `<div class="showcase-empty">
    <div class="empty-orb">🔒</div>
    <div>Vacío</div>
  </div>`;
}
function showcaseScene() {
  const pinnedIds = ['racha-30-dias', 'notas-creadas', 'oido-atento'];
  const latestIds = ['paginas-1000', 'tts-uso'];
  const showcaseDefs = [
    ...pinnedIds.map((id) => {
      if (id === 'notas-creadas') return { def: defById(id), state: buildState(defById(id), 3), pinned: true };
      const d = defById(id);
      return { def: d, state: buildState(d, d.phases[d.phases.length - 1].target, true), pinned: true };
    }),
    ...latestIds.map((id) => {
      const d = defById(id);
      return { def: d, state: buildState(d, d.phases[d.phases.length - 1].target, true), pinned: false };
    }),
  ];
  const slots = showcaseDefs.map((s) => showcaseSlotHTML(s.def, s.state, s.pinned));
  while (slots.length < 6) slots.push(showcaseEmptyHTML());
  const unlockedCount = sceneStates('partial').filter((s) => s.unlocked).length;
  const stats = [
    ['⏱', 'Tiempo total', '14 h 22 min'], ['📖', 'Sesiones', '23'], ['✅', 'Libros terminados', '7'],
    ['📊', 'Media diaria', '26 min'], ['🔥', 'Racha actual', '5 días'], ['🏅', 'Racha más larga', '30 días'],
  ];
  return `<div class="stats-scene">
    <div class="stats-appbar">
      <strong>Estadísticas de lectura</strong>
      <span style="color:var(--muted)">↻</span>
    </div>
    <div class="stats-banner">☁ <span>Sincronización de lectura correcta · los logros también se sincronizan por blobs</span></div>
    <div class="stats-grid">
      ${stats.map(([icon, label, value]) => `<div class="stat-card"><div class="label">${icon} ${label}</div><div class="value">${value}</div></div>`).join('')}
    </div>
    <div class="showcase-card">
      <div class="showcase-head">
        <span>🏆</span>
        <strong>Expositor de logros</strong>
        <span style="font-size:12.5px;font-weight:700">${unlockedCount} de ${ACH.length} logros</span>
      </div>
      <div class="bar" style="margin-top:8px"><i style="width:${(unlockedCount / ACH.length * 100).toFixed(1)}%"></i></div>
      <div class="showcase-slots">${slots.join('')}</div>
      <div style="display:flex;justify-content:flex-end;margin-top:10px">
        <button class="btn-primary" data-goto="partial">Ver todos los logros →</button>
      </div>
    </div>
    <p class="hint">El expositor se muestra en local aunque falle la carga de estadísticas del plugin. Las 6 ranuras muestran logros fijados o los últimos desbloqueados.</p>
  </div>`;
}

function raritiesScene() {
  const samples = [
    ['common', 'racha-2-dias', 'Círculo · borde fino mate'],
    ['uncommon', 'racha-7-dias', 'Bisel / hexágono · cinta discreta'],
    ['rare', 'racha-30-dias', 'Octágono · marco metálico + destello'],
    ['epic', 'racha-90-dias', 'Escudo · doble marco + gemas + halo'],
    ['legendary', 'racha-365-dias', 'Laurel · filigrana + micro-brillo'],
  ];
  return `<div class="rarity-gallery">
    ${samples.map(([rarity, defId, note]) => {
      const R = RARITY[rarity];
      const def = defById(defId);
      return `<div class="rarity-tile" style="--tier:${R.color}">
        <h3 style="color:${R.color}">${R.label}</h3>
        <div class="rarity-pair">
          <div>
            ${badgeHTML(def, { rarity, unlocked: true, size: 112 })}
            <div class="rarity-mini-label">Desbloqueado</div>
          </div>
          <div>
            ${badgeHTML(def, { rarity, unlocked: false, size: 112 })}
            <div class="rarity-mini-label">Bloqueado</div>
          </div>
        </div>
        <p>${esc(note)}</p>
        <p>Marco distinto por geometría y texto, no solo por color.</p>
      </div>`;
    }).join('')}
  </div>`;
}

/* Frame lab + rendering / navigation */
const FRAME_CONCEPTS = [
  { id: 'classic', label: 'Cl?sico (actual)', short: 'El dise?o actual de la app', desc: 'Marco de referencia actual: anillo met?lico fino con forma por rareza y pocos adornos.' },
  { id: 'radiant', label: 'A ? Radiante', short: 'Aro grueso + brillo giratorio + aura', desc: 'Aro met?lico grueso con degradado, arco de luz giratorio, rayos, aura pulsante y estrellas orbitando.' },
  { id: 'runic', label: 'B ? R?nico', short: 'Runas, muescas y anillo contrarrotatorio', desc: 'Marco con muescas radiales, anillo interior punteado y aro exterior girando en sentido contrario.' },
  { id: 'crystal', label: 'C ? Cristal', short: 'Facetas, destello diagonal y prismas', desc: 'Borde facetado con doble anillo, destello diagonal animado y l?neas de luz que recorren el medall?n.' },
  { id: 'heraldic', label: 'D ? Her?ldico', short: 'Cinta inferior, gemas y emblema', desc: 'Marco noble con cinta inferior, gemas pulsantes, doble aro y resplandor interior c?lido.' },
  { id: 'laurel', label: 'E ? Laurel', short: 'Hojas animadas y polen flotante', desc: 'Corona de hojas que se mecen alrededor del medall?n, con part?culas doradas flotando en rarezas altas.' },
  { id: 'arcane', label: 'F ? Arcano', short: 'C?rculo m?gico, orbes y arcos giratorios', desc: 'Anillos m?gicos superpuestos, marcas radiales, orbes en ?rbita y arcos que giran en ambos sentidos.' },
];
const RARITY_ORDER = ['common', 'uncommon', 'rare', 'epic', 'legendary'];
const LAB_DEFS = {
  common: 'racha-2-dias',
  uncommon: 'racha-7-dias',
  rare: 'racha-30-dias',
  epic: 'racha-90-dias',
  legendary: 'racha-365-dias',
};
const SHAPE_LABEL = {
  common: 'C?rculo', uncommon: 'Bisel hexagonal', rare: 'Oct?gono',
  epic: 'Escudo', legendary: 'Laurel circular',
};
let currentFrameConcept = 'radiant';
let labRarity = 'rare';

function labDefFor(rarity) {
  return defById(LAB_DEFS[rarity]) || ACH[0];
}

function frameLabScene() {
  const concept = FRAME_CONCEPTS.find((c) => c.id === currentFrameConcept) || FRAME_CONCEPTS[1];
  const R = RARITY[labRarity];
  const def = labDefFor(labRarity);
  const target = def.phases[def.phases.length - 1].target;
  const state = buildState(def, target, true);
  const conceptPills = FRAME_CONCEPTS.map((c) => `
    <button class="pill ${c.id === currentFrameConcept ? 'active' : ''}"
      data-lab-concept="${c.id}" title="${esc(c.short)}"
      style="${c.id === currentFrameConcept ? `background:${R.color}22;color:${R.color};` : ''}">${esc(c.label)}</button>`).join('');
  const rarityPills = RARITY_ORDER.map((r) => {
    const rr = RARITY[r];
    return `<button class="pill ${r === labRarity ? 'active' : ''}" data-lab-rarity="${r}"
      style="${r === labRarity ? `background:${rr.color}22;color:${rr.color};` : `color:${rr.color};`}">${rr.label}</button>`;
  }).join('');
  const allRarities = RARITY_ORDER.map((r) => {
    const rr = RARITY[r];
    const d = labDefFor(r);
    return `<div class="lab-rarity-item ${r === labRarity ? 'selected' : ''}" data-lab-rarity="${r}">
      ${badgeHTML(d, { rarity: r, unlocked: true, size: 104 })}
      <div class="name" style="color:${rr.color}">${rr.label}</div>
      <div class="sub">${SHAPE_LABEL[r]}</div>
    </div>`;
  }).join('');
  const allConcepts = FRAME_CONCEPTS.map((c) => `
    <div class="lab-concept-item ${c.id === currentFrameConcept ? 'selected' : ''}" data-lab-concept="${c.id}">
      ${badgeHTML(def, { rarity: labRarity, unlocked: true, size: 96, concept: c.id })}
      <div class="name">${esc(c.label)}</div>
      <div class="sub">${esc(c.short)}</div>
    </div>`).join('');
  return `
    <div class="lab-note">?? <strong>Zona de pruebas:</strong> estos marcos son solo una simulaci?n visual en <code>tool/achievements_preview</code>. No se han aplicado a la app ni modifican el dise?o actual de logros. Cambia el marco arriba o en las tarjetas y recorre las dem?s pesta?as para verlo en contexto.</div>
    <div class="lab-controls">
      <div class="lab-control-group">
        <h4>Concepto de marco</h4>
        <div class="pill-row">${conceptPills}</div>
      </div>
      <div class="lab-control-group">
        <h4>Rareza de ejemplo</h4>
        <div class="pill-row">${rarityPills}</div>
      </div>
    </div>
    <div class="lab-hero">
      <div class="lab-hero-card dark-stage">
        <div class="lab-hero-pair">
          <div>
            ${badgeHTML(def, { rarity: labRarity, unlocked: true, size: 172 })}
            <div class="lab-hero-caption">Desbloqueado</div>
          </div>
          <div>
            ${badgeHTML(def, { rarity: labRarity, unlocked: false, size: 172 })}
            <div class="lab-hero-caption">Bloqueado</div>
          </div>
        </div>
        <div class="lab-hero-name" style="color:${R.color}">${esc(concept.label)} ? ${R.label}</div>
        <div class="lab-hero-desc">${esc(concept.desc)}</div>
      </div>
      <div class="lab-hero-card">
        <div class="lab-hero-name">C?mo queda en una tarjeta</div>
        <div class="sample-card-wrap">${renderCard(def, state)}</div>
        <div class="lab-hero-caption">Contador, barra y marco comparten la rareza de la fase activa.</div>
      </div>
    </div>
    <div class="lab-row-card">
      <h3>Todas las rarezas con este marco</h3>
      <p>La geometr?a sigue distinguiendo cada nivel sin depender solo del color.</p>
      <div class="lab-rarity-row">${allRarities}</div>
    </div>
    <div class="lab-row-card">
      <h3>Todos los marcos con rareza ${R.label}</h3>
      <p>Pulsa cualquiera para probarlo en el resto de la simulaci?n.</p>
      <div class="lab-concept-row">${allConcepts}</div>
    </div>`;
}

let currentScene = 'framelab';
const app = document.getElementById('app');
const frameSelect = document.getElementById('frameSelect');

function render() {
  document.querySelectorAll('#sceneTabs button').forEach((b) => {
    b.classList.toggle('active', b.dataset.scene === currentScene);
  });
  if (frameSelect) frameSelect.value = currentFrameConcept;
  if (currentScene === 'framelab') app.innerHTML = frameLabScene();
  else if (currentScene === 'all') app.innerHTML = gridScene('all');
  else if (currentScene === 'partial') app.innerHTML = gridScene('partial');
  else if (currentScene === 'locked') app.innerHTML = gridScene('locked');
  else if (currentScene === 'popup') app.innerHTML = popupScene();
  else if (currentScene === 'showcase') app.innerHTML = showcaseScene();
  else if (currentScene === 'rarities') app.innerHTML = raritiesScene();
  window.scrollTo({ top: 0, behavior: 'instant' });
}

function replayPopup() {
  const layer = document.getElementById('confettiLayer');
  const card = document.getElementById('celebrationCard');
  if (!layer || !card) return;
  const option = POPUP_OPTIONS[popupOptionIndex];
  const event = popupEventFor(option);
  layer.innerHTML = confettiHTML(RARITY[event.rarity].color);
  card.classList.remove('closing');
  card.style.animation = 'none';
  void card.offsetWidth;
  card.style.animation = '';
}

document.getElementById('sceneTabs').addEventListener('click', (ev) => {
  const btn = ev.target.closest('button[data-scene]');
  if (!btn) return;
  currentScene = btn.dataset.scene;
  render();
});

if (frameSelect) {
  frameSelect.addEventListener('change', () => {
    currentFrameConcept = frameSelect.value;
    render();
  });
}

app.addEventListener('click', (ev) => {
  const labConcept = ev.target.closest('[data-lab-concept]');
  if (labConcept) {
    currentFrameConcept = labConcept.dataset.labConcept;
    render();
    return;
  }
  const labRarityEl = ev.target.closest('[data-lab-rarity]');
  if (labRarityEl) {
    labRarity = labRarityEl.dataset.labRarity;
    render();
    return;
  }
  const option = ev.target.closest('button[data-popup-option]');
  if (option) {
    popupOptionIndex = Number(option.dataset.popupOption);
    render();
    return;
  }
  if (ev.target.closest('#replayPopup')) {
    replayPopup();
    return;
  }
  const goto = ev.target.closest('[data-goto]');
  if (goto) {
    currentScene = goto.dataset.goto;
    render();
  }
});

document.getElementById('themeToggle').addEventListener('click', () => {
  const html = document.documentElement;
  const next = html.dataset.theme === 'dark' ? 'light' : 'dark';
  html.dataset.theme = next;
  document.getElementById('themeToggle').textContent = next === 'dark' ? '?? Tema' : '?? Tema';
});

render();
