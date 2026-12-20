/* Experimental frame concepts for the achievements preview (preview-only).
   Not used by the Flutter app; lib/widgets/rarity_frame_painter.dart is untouched. */
(function () {
  const RARITY = {
    common: { label: 'Común', color: '#9FA8B2', dark: '#5C6670', shape: 'circle' },
    uncommon: { label: 'Poco común', color: '#4CAF7A', dark: '#1E6B47', shape: 'bevel' },
    rare: { label: 'Raro', color: '#4A90E2', dark: '#1E4E8C', shape: 'octagon' },
    epic: { label: 'Épico', color: '#9C6ADE', dark: '#5A2D8C', shape: 'shield' },
    legendary: { label: 'Legendario', color: '#FFB300', dark: '#8A5A00', shape: 'laurel' },
  };
  const RANK = { common: 0, uncommon: 1, rare: 2, epic: 3, legendary: 4 };
  let uid = 0;
  const nid = () => 'fh' + (++uid);

  function mix(hex1, hex2, t) {
    const c1 = hex1.replace('#', ''), c2 = hex2.replace('#', '');
    const p = (c, i) => parseInt(c.slice(i, i + 2), 16);
    const v = [0, 2, 4].map((i) => Math.round(p(c1, i) * (1 - t) + p(c2, i) * t));
    return '#' + v.map((n) => n.toString(16).padStart(2, '0')).join('');
  }
  function sparkle(x, y, r, color, cls = '') {
    const p = [
      [x, y - r], [x + r * .2, y - r * .2], [x + r, y], [x + r * .2, y + r * .2],
      [x, y + r], [x - r * .2, y + r * .2], [x - r, y], [x - r * .2, y - r * .2],
    ].map((pt) => pt.map((n) => n.toFixed(2)).join(',')).join(' ');
    return `<polygon${cls ? ` class="${cls}"` : ''} points="${p}" fill="${color}" stroke="none" />`;
  }
  function gem(x, y, r, color) {
    return `<polygon points="${x},${y - r} ${x + r * .7},${y} ${x},${y + r} ${x - r * .7},${y}" fill="${color}" stroke="none" />`;
  }

  function shapeOuter(rarity) {
    switch (rarity) {
      case 'uncommon':
        return `<polygon points="50,4 88,18 96,50 88,82 50,96 12,82 4,50 12,18" />`;
      case 'rare':
        return `<polygon points="30,4 70,4 96,30 96,70 70,96 30,96 4,70 4,30" />`;
      case 'epic':
        return `<path d="M50 4 L92 20 L86 66 L50 96 L14 66 L8 20 Z" />`;
      case 'common':
      case 'legendary':
      default:
        return `<circle cx="50" cy="50" r="46" />`;
    }
  }

  function colors(rarity, locked) {
    const R = RARITY[rarity] || RARITY.common;
    return {
      R,
      color: R.color,
      dark: R.dark,
      light: locked ? '#A5ABB2' : mix(R.color, '#FFFFFF', 0.58),
      stroke: locked ? '#8A8F96' : R.color,
    };
  }

  function defsFor(gid, rarity) {
    const c = colors(rarity, false);
    return `<defs><linearGradient id="${gid}" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="${c.color}" />
      <stop offset="32%" stop-color="${c.light}" />
      <stop offset="66%" stop-color="${c.dark}" />
      <stop offset="100%" stop-color="${c.color}" />
    </linearGradient></defs>`;
  }

  function motif(rarity, light, animated = false) {
    const gemCls = animated ? 'gem-pulse' : '';
    switch (rarity) {
      case 'uncommon':
        return `<g class="${animated ? 'runes-glow' : ''}">${gem(50, 3.2, 3, light)}${gem(50, 96.8, 3, light)}</g>`;
      case 'rare':
        return `<g>${sparkle(80, 20, 6.8, light)}${sparkle(20, 76, 3.5, light)}</g>`;
      case 'epic':
        return `<g class="${gemCls}" style="transform-origin:50px 50px">${gem(50, 7, 5, light)}${gem(93, 50, 5, light)}${gem(50, 93, 5, light)}${gem(7, 50, 5, light)}</g>`;
      case 'legendary':
        return `<g>${sparkle(50, 6, 6.4, '#FFFFFF')}${sparkle(83, 24, 4.6, light)}${sparkle(17, 76, 4.2, light)}</g>`;
      default:
        return '';
    }
  }

  function rays(count, r1, r2, color, width = 1.2, opacity = 0.55) {
    let s = '';
    for (let i = 0; i < count; i++) {
      const a = -Math.PI / 2 + i * (2 * Math.PI / count);
      const x1 = (50 + Math.cos(a) * r1).toFixed(2);
      const y1 = (50 + Math.sin(a) * r1).toFixed(2);
      const x2 = (50 + Math.cos(a) * r2).toFixed(2);
      const y2 = (50 + Math.sin(a) * r2).toFixed(2);
      s += `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" />`;
    }
    return `<g stroke="${color}" stroke-width="${width}" stroke-linecap="round" opacity="${opacity}">${s}</g>`;
  }

  function ticks(count, r1, r2, color, width = 1.3, opacity = 0.85) {
    let s = '';
    for (let i = 0; i < count; i++) {
      const a = i * (2 * Math.PI / count) - Math.PI / 2;
      const x1 = (50 + Math.cos(a) * r1).toFixed(2);
      const y1 = (50 + Math.sin(a) * r1).toFixed(2);
      const x2 = (50 + Math.cos(a) * r2).toFixed(2);
      const y2 = (50 + Math.sin(a) * r2).toFixed(2);
      s += `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" />`;
    }
    return `<g stroke="${color}" stroke-width="${width}" stroke-linecap="round" opacity="${opacity}">${s}</g>`;
  }

  function laurelLeaves(rarity, light, color, dark) {
    const counts = { common: 12, uncommon: 14, rare: 18, epic: 22, legendary: 26 };
    const n = counts[rarity] || 16;
    const parts = [];
    for (let i = 0; i < n; i++) {
      const angle = i * (360 / n);
      // Leave a small gap at the top for the crown/star.
      const diff = ((angle - 270 + 540) % 360) - 180;
      if (Math.abs(diff) < 15) continue;
      const side = diff > 0 ? 24 : -24;
      const fill = i % 3 === 0 ? light : (i % 3 === 1 ? color : dark);
      parts.push(`<g class="leaf-sway" style="animation-delay:${(i * 0.13).toFixed(2)}s">
        <g transform="rotate(${angle.toFixed(1)} 50 50) translate(50 9.4) rotate(${side})">
          <ellipse cx="0" cy="0" rx="2.25" ry="4.7" fill="${fill}" opacity=".92" />
          <line x1="0" y1="-3" x2="0" y2="3" stroke="${light}" stroke-width=".5" opacity=".55" />
        </g>
      </g>`);
    }
    return `<g>${parts.join('')}</g>`;
  }

  function shape(g) {
    return `<g fill="none" stroke-linejoin="round">${g}</g>`;
  }

  function scaled(rarity, scale) {
    return `<g transform="translate(50 50) scale(${scale}) translate(-50 -50)">${shapeOuter(rarity)}</g>`;
  }

  // --- Classic (current app reference) -------------------------------------
  function frameClassic(rarity) {
    const c = colors(rarity, false);
    const gid = nid();
    const outer = shapeOuter(rarity);
    const inner = (rarity === 'uncommon' || rarity === 'rare' || rarity === 'epic')
      ? `<g fill="none" stroke="${c.light}" stroke-width="1.4" opacity=".9">${scaled(rarity, 0.8)}</g>`
      : '';
    return `<svg viewBox="0 0 100 100" aria-hidden="true">${defsFor(gid, rarity)}
      <g fill="none" stroke="url(#${gid})" stroke-width="4.4" stroke-linejoin="round">${outer}</g>
      ${inner}${motif(rarity, c.light, false)}
    </svg>`;
  }

  // --- A · Radiante --------------------------------------------------------
  function frameRadiant(rarity) {
    const c = colors(rarity, false);
    const gid = nid();
    const outer = shapeOuter(rarity);
    const rayCount = rarity === 'legendary' ? 16 : rarity === 'epic' ? 12 : rarity === 'rare' ? 8 : 0;
    return `<svg viewBox="0 0 100 100" aria-hidden="true">${defsFor(gid, rarity)}
      <g fill="none" stroke="${c.dark}" stroke-width="8.5" stroke-linejoin="round" opacity=".34">${outer}</g>
      ${rayCount ? `<g class="ring-spin-rev">${rays(rayCount, 47.5, 53.8, c.light, 1.15, rarity === 'legendary' ? .85 : .55)}</g>` : ''}
      <g fill="none" stroke="url(#${gid})" stroke-width="4.8" stroke-linejoin="round">${outer}</g>
      <g fill="none" stroke="${c.light}" stroke-width="1.55" opacity=".88">${scaled(rarity, 0.82)}</g>
      <g class="ring-spin" fill="none" stroke="#FFFFFF" stroke-width="1.65" opacity=".82" stroke-linecap="round" stroke-dasharray="26 210">${outer}</g>
      <g class="ring-spin-rev" fill="none" stroke="${c.light}" stroke-width="1.1" opacity=".55" stroke-linecap="round" stroke-dasharray="10 230">${outer}</g>
      ${rayCount ? `<g class="ring-spin">${rays(rayCount, 53.8, 57.2, c.light, 1, .5)}</g>` : ''}
      ${motif(rarity, c.light, true)}
    </svg>`;
  }

  // --- B · Rúnico ----------------------------------------------------------
  function frameRunic(rarity) {
    const c = colors(rarity, false);
    const gid = nid();
    const outer = shapeOuter(rarity);
    const tickCount = { common: 12, uncommon: 16, rare: 20, epic: 24, legendary: 28 }[rarity] || 16;
    return `<svg viewBox="0 0 100 100" aria-hidden="true">${defsFor(gid, rarity)}
      <g fill="none" stroke="${c.dark}" stroke-width="7" stroke-linejoin="round" opacity=".3">${outer}</g>
      <g class="ring-spin-rev" fill="none" stroke="${c.light}" stroke-width="1.25" opacity=".62" stroke-linecap="round" stroke-dasharray="4.5 8.5">${outer}</g>
      <g fill="none" stroke="url(#${gid})" stroke-width="4" stroke-linejoin="round">${outer}</g>
      <g fill="none" stroke="${c.light}" stroke-width="1.2" opacity=".85" stroke-dasharray="2 4">${scaled(rarity, 0.79)}</g>
      <g class="runes-glow">${ticks(tickCount, 39.2, 43.8, c.light, 1.35, .95)}</g>
      <g class="ring-spin" fill="none" stroke="#FFFFFF" stroke-width="1.1" opacity=".48" stroke-linecap="round" stroke-dasharray="14 230">${outer}</g>
      ${motif(rarity, c.light, true)}
    </svg>`;
  }

  // --- C · Cristal ---------------------------------------------------------
  function frameCrystal(rarity) {
    const c = colors(rarity, false);
    const gid = nid();
    const outer = shapeOuter(rarity);
    return `<svg viewBox="0 0 100 100" aria-hidden="true">${defsFor(gid, rarity)}
      <g fill="none" stroke="${c.dark}" stroke-width="7.5" stroke-linejoin="round" opacity=".3">${outer}</g>
      <g fill="none" stroke="url(#${gid})" stroke-width="5" stroke-linejoin="round">${outer}</g>
      <g fill="none" stroke="${c.light}" stroke-width="2.1" opacity=".95" stroke-linejoin="round">${scaled(rarity, 0.87)}</g>
      <g fill="none" stroke="#FFFFFF" stroke-width="1" opacity=".5" stroke-dasharray="8 5">${scaled(rarity, 0.78)}</g>
      <g class="ring-spin" fill="none" stroke="#FFFFFF" stroke-width="1.45" opacity=".78" stroke-linecap="round" stroke-dasharray="18 240">${outer}</g>
      ${rays(6, 37.5, 43.5, c.light, 1, .36)}
      ${motif(rarity, c.light, true)}
    </svg>`;
  }

  // --- D · Heráldico -------------------------------------------------------
  function frameHeraldic(rarity) {
    const c = colors(rarity, false);
    const gid = nid();
    const outer = shapeOuter(rarity);
    return `<svg viewBox="0 0 100 100" aria-hidden="true">${defsFor(gid, rarity)}
      <g fill="none" stroke="${c.dark}" stroke-width="9" stroke-linejoin="round" opacity=".46">${outer}</g>
      <g fill="none" stroke="url(#${gid})" stroke-width="5.25" stroke-linejoin="round">${outer}</g>
      <g fill="none" stroke="${c.light}" stroke-width="1.8" opacity=".9" stroke-linejoin="round">${scaled(rarity, 0.83)}</g>
      <path d="M19 80 Q50 98 81 80" fill="none" stroke="${c.dark}" stroke-width="6" stroke-linecap="round" opacity=".92"/>
      <path d="M19 80 Q50 98 81 80" fill="none" stroke="url(#${gid})" stroke-width="3.2" stroke-linecap="round"/>
      <path d="M24 80 Q50 93 76 80" fill="none" stroke="${c.light}" stroke-width="1" opacity=".8" stroke-linecap="round"/>
      <g class="gem-pulse" style="transform-origin:50px 50px">${gem(50, 6.2, 4.8, c.light)}${gem(93, 50, 4.2, c.light)}${gem(7, 50, 4.2, c.light)}</g>
      <g fill="none" stroke="${c.light}" stroke-width="1.1" opacity=".55"><circle cx="16" cy="50" r="3.4"/><circle cx="84" cy="50" r="3.4"/></g>
      ${motif(rarity, c.light, false)}
    </svg>`;
  }

  // --- E · Laurel ----------------------------------------------------------
  function frameLaurel(rarity) {
    const c = colors(rarity, false);
    const gid = nid();
    const outer = shapeOuter(rarity);
    return `<svg viewBox="0 0 100 100" aria-hidden="true">${defsFor(gid, rarity)}
      <g fill="none" stroke="${c.dark}" stroke-width="5" stroke-linejoin="round" opacity=".32">${outer}</g>
      <g fill="none" stroke="url(#${gid})" stroke-width="2.9" stroke-linejoin="round">${outer}</g>
      <g fill="none" stroke="${c.light}" stroke-width="1.2" opacity=".8">${scaled(rarity, 0.84)}</g>
      ${laurelLeaves(rarity, c.light, c.color, c.dark)}
      <g class="ring-spin" fill="none" stroke="#FFFFFF" stroke-width="1" opacity=".55" stroke-linecap="round" stroke-dasharray="12 220">${outer}</g>
      ${rarity === 'legendary' || rarity === 'epic' ? `<g class="gem-pulse">${gem(50, 4, 4.4, '#FFFFFF')}</g>` : ''}
      ${motif(rarity, c.light, true)}
    </svg>`;
  }

  // --- F · Arcano ----------------------------------------------------------
  function frameArcane(rarity) {
    const c = colors(rarity, false);
    const gid = nid();
    const outer = shapeOuter(rarity);
    const orbCount = { common: 2, uncommon: 2, rare: 3, epic: 4, legendary: 5 }[rarity] || 2;
    let orbs = '';
    for (let i = 0; i < orbCount; i++) {
      const a = -Math.PI / 2 + i * (2 * Math.PI / orbCount);
      orbs += `<circle cx="${(50 + 40.5 * Math.cos(a)).toFixed(2)}" cy="${(50 + 40.5 * Math.sin(a)).toFixed(2)}" r="2" fill="${c.light}" stroke="none" style="filter:drop-shadow(0 0 3px ${c.color})" />`;
    }
    return `<svg viewBox="0 0 100 100" aria-hidden="true">${defsFor(gid, rarity)}
      <g fill="none" stroke="${c.dark}" stroke-width="6.5" stroke-linejoin="round" opacity=".32">${outer}</g>
      <g fill="none" stroke="url(#${gid})" stroke-width="3.4" stroke-linejoin="round">${outer}</g>
      <g fill="none" stroke="${c.light}" stroke-width="1.3" opacity=".82" stroke-linejoin="round">${scaled(rarity, 0.86)}</g>
      <g class="ring-spin" fill="none" stroke="${c.light}" stroke-width="1.55" opacity=".88" stroke-linecap="round" stroke-dasharray="18 150">${outer}</g>
      <g class="ring-spin-rev" fill="none" stroke="#FFFFFF" stroke-width="1.05" opacity=".52" stroke-linecap="round" stroke-dasharray="5 170">${outer}</g>
      ${ticks(24, 38.5, 44.2, c.light, 1, .55)}
      <g class="ring-spin-fast">${orbs}</g>
      ${rarity === 'legendary' ? `<g class="ring-spin-rev">${rays(12, 48, 54.5, c.light, 1.1, .68)}</g>` : ''}
      ${motif(rarity, c.light, true)}
    </svg>`;
  }

  function frameLocked(rarity) {
    const outer = shapeOuter(rarity);
    return `<svg viewBox="0 0 100 100" aria-hidden="true">
      <g fill="none" stroke="#8A8F96" stroke-width="3.8" stroke-linejoin="round" stroke-linecap="round" stroke-dasharray="3.4 3">${outer}</g>
      <g fill="none" stroke="#8A8F96" stroke-width="1.15" opacity=".5" stroke-dasharray="2 3">${scaled(rarity, 0.8)}</g>
    </svg>`;
  }

  const FRAME_BUILDERS = {
    classic: frameClassic,
    radiant: frameRadiant,
    runic: frameRunic,
    crystal: frameCrystal,
    heraldic: frameHeraldic,
    laurel: frameLaurel,
    arcane: frameArcane,
  };

  window.buildFrameSvg = function (concept, rarity, locked) {
    if (locked) return frameLocked(rarity);
    const builder = FRAME_BUILDERS[concept] || frameClassic;
    return builder(rarity);
  };

  function seeded(seed) {
    let s = seed % 2147483647;
    if (s <= 0) s += 2147483646;
    return () => {
      s = (s * 16807) % 2147483647;
      return (s - 1) / 2147483646;
    };
  }

  window.buildFrameFx = function (concept, rarity, unlocked, size) {
    if (!unlocked || concept === 'classic') return '';
    const idx = RANK[rarity] ?? 0;
    const shapeName = (RARITY[rarity] || RARITY.common).shape;
    const parts = [];
    const showAura = ['radiant', 'crystal', 'heraldic', 'laurel', 'arcane'].includes(concept);
    const showShine = ['radiant', 'crystal', 'heraldic', 'arcane'].includes(concept);
    const showOrbit = ['radiant', 'crystal', 'arcane'].includes(concept);
    const showParticles = (concept === 'laurel' && idx >= 2) ||
      (concept === 'arcane' && idx >= 2) ||
      idx >= 3;
    if (showAura) {
      const cls = idx >= 3 || (concept === 'arcane' && idx >= 2)
        ? 'strong' : idx === 0 ? 'soft' : '';
      parts.push(`<div class="badge-aura ${cls}"></div>`);
    }
    if (showShine) {
      parts.push(`<div class="shine-layer shape-${shapeName}"><div class="shine-beam ${concept === 'crystal' ? 'slow' : ''}" style="--shine-delay:${(idx * 0.37).toFixed(2)}s"></div></div>`);
    }
    if (showParticles) {
      const count = idx >= 4 ? 8 : idx >= 3 ? 6 : 4;
      const rand = seeded(19 + idx * 31 + concept.length * 7);
      for (let i = 0; i < count; i++) {
        const left = (12 + rand() * 76).toFixed(1);
        const top = (12 + rand() * 76).toFixed(1);
        const dur = (2.8 + rand() * 2.2).toFixed(2);
        const delay = (rand() * 2.4).toFixed(2);
        parts.push(`<span class="frame-particle" style="left:${left}%;top:${top}%;--dur:${dur}s;--delay:${delay}s"></span>`);
      }
    }
    if (showOrbit) {
      const counts = concept === 'radiant' ? [0, 1, 2, 3, 4] : concept === 'arcane' ? [1, 1, 2, 3, 4] : [0, 1, 1, 2, 3];
      const count = counts[idx] ?? 0;
      if (count > 0) {
        const radius = Math.round(size * 0.56);
        const stars = [];
        for (let i = 0; i < count; i++) {
          const angle = (i * 360 / count) + 25;
          stars.push(`<span class="orbit-anchor" style="transform:rotate(${angle}deg) translateY(-${radius}px) rotate(${-angle}deg)">
            <span class="orbit-bullet" style="--star-delay:${(i * 0.33).toFixed(2)}s">✦</span>
          </span>`);
        }
        parts.push(`<div class="orbit-ring ${concept === 'arcane' ? 'rev' : ''}">${stars.join('')}</div>`);
      }
    }
    if (concept === 'heraldic') {
      parts.push('<div class="badge-ribbon-glow"></div>');
    }
    return parts.join('');
  };
})();
