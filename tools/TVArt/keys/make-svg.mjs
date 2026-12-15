// Draws keys.svg: the slot and the four skip keys (ADR 0018), up and pressed, for ../make-keys.ps1.
// Atlas 256 x 128: slot 106 x 16 at (0,0); keys 24 x 12 at (32*i, 32) up and (32*i, 56) pressed.
import fs from 'fs';

const keys = [-2, -1, 1, 2];

function triangle(x, y, way, fill) {
  return `<path d="M${x - 2.4 * way} ${y - 3.3} L${x + 2.6 * way} ${y} L${x - 2.4 * way} ${y + 3.3} Z" fill="${fill}"/>`;
}

function key(x, y, arrows, down) {
  const dy = down ? .7 : 0, way = Math.sign(arrows), count = Math.abs(arrows);
  const mark = (oy, fill) => {
    let out = '';
    for (let i = 0; i < count; i++) out += triangle(x + 12 + (i - (count - 1) / 2) * 5.4, y + 5.7 + dy + oy, way, fill);
    return out;
  };
  return `<g>
    <rect x="${x}" y="${y + dy}" width="24" height="${12 - dy}" rx="2.6" fill="url(#${down ? 'sideDown' : 'side'})"/>
    <rect x="${x + .8}" y="${y + .7 + dy}" width="22.4" height="9.8" rx="2" fill="url(#${down ? 'capDown' : 'cap'})"/>
    <rect x="${x + 1.2}" y="${y + 1.1 + dy}" width="21.6" height="9" rx="1.7" fill="none" stroke="url(#rim)" stroke-width=".8" opacity="${down ? .3 : .9}"/>
    ${mark(.8, down ? '#e0a048' : '#ffe9a6')}${mark(0, '#2b1002')}
  </g>`;
}

const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="128" viewBox="0 0 256 128">
<defs>
  <linearGradient id="well" x2="0" y2="1"><stop offset="0" stop-color="#120602"/><stop offset="1" stop-color="#341708"/></linearGradient>
  <linearGradient id="lip" x2="0" y2="1"><stop offset="0" stop-color="#6b3609"/><stop offset="1" stop-color="#ffdf85"/></linearGradient>
  <linearGradient id="side" x2="0" y2="1"><stop offset="0" stop-color="#d99a35"/><stop offset="1" stop-color="#70400f"/></linearGradient>
  <linearGradient id="sideDown" x2="0" y2="1"><stop offset="0" stop-color="#5d300a"/><stop offset="1" stop-color="#7a4411"/></linearGradient>
  <linearGradient id="cap" x2="0" y2="1"><stop offset="0" stop-color="#ffe48a"/><stop offset=".35" stop-color="#f0b43c"/><stop offset="1" stop-color="#c07a1c"/></linearGradient>
  <linearGradient id="capDown" x2="0" y2="1"><stop offset="0" stop-color="#8a500d"/><stop offset="1" stop-color="#bd8026"/></linearGradient>
  <linearGradient id="rim" x2="0" y2="1"><stop offset="0" stop-color="#fff6c8"/><stop offset=".5" stop-color="#ffd768" stop-opacity=".3"/><stop offset="1" stop-color="#7c430c" stop-opacity=".7"/></linearGradient>
</defs>
<rect x=".4" y=".4" width="105.2" height="15.2" rx="3.8" fill="url(#well)" stroke="url(#lip)" stroke-width=".8"/>
${keys.map((k, i) => key(32 * i, 32, k, false)).join('\n')}
${keys.map((k, i) => key(32 * i, 56, k, true)).join('\n')}
</svg>
`;
fs.writeFileSync(new URL('keys.svg', import.meta.url), svg);
