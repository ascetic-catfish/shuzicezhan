import * as THREE from 'three';
import { OrbitControls } from './vendor/OrbitControls.js';
import { RoundedBoxGeometry } from './vendor/RoundedBoxGeometry.js';

const root = document.querySelector('#view');
const scene = new THREE.Scene();
scene.background = new THREE.Color(0x171613);
scene.fog = new THREE.FogExp2(0x171613, 0.0065);

const camera = new THREE.PerspectiveCamera(43, innerWidth / innerHeight, 0.1, 180);
const heroView = { position: new THREE.Vector3(-2.8, 1.85, 23.4), target: new THREE.Vector3(0, 5.4, 4.2) };
camera.position.copy(heroView.position);

const renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(devicePixelRatio, 1.0));
renderer.setSize(innerWidth, innerHeight);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = .92;
root.appendChild(renderer.domElement);

const controls = new OrbitControls(camera, renderer.domElement);
controls.target.copy(heroView.target);
controls.enableDamping = true;
controls.dampingFactor = 0.055;
controls.minDistance = 7;
controls.maxDistance = 35;
controls.maxPolarAngle = Math.PI * 0.48;
controls.minPolarAngle = 0.28;
controls.update();
window.__museumStudy = { scene, camera, renderer, controls, THREE };
renderer.domElement.addEventListener('dblclick', () => {
  camera.position.copy(heroView.position);
  controls.target.copy(heroView.target);
  controls.update();
});

// Subtle procedural texture plates. The mapping is kept at architectural scale;
// the detail reads as stone/wood grain rather than tiled game noise.
function makeStoneMap(kind = 'travertine') {
  const c = document.createElement('canvas'); c.width = c.height = 1024;
  const ctx = c.getContext('2d');
  const warm = kind === 'travertine';
  ctx.fillStyle = warm ? '#bcb09d' : '#655e53'; ctx.fillRect(0, 0, 1024, 1024);
  const img = ctx.getImageData(0, 0, 1024, 1024), d = img.data;
  let seed = warm ? 23842 : 55473;
  const rand = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
  for (let i = 0; i < d.length; i += 4) {
    const n = (rand() - .5) * 14;
    d[i] = Math.max(0, Math.min(255, d[i] + n));
    d[i + 1] = Math.max(0, Math.min(255, d[i + 1] + n * .92));
    d[i + 2] = Math.max(0, Math.min(255, d[i + 2] + n * .78));
    d[i + 3] = 255;
  }
  ctx.putImageData(img, 0, 0);
  // Soft cloudy mineral variation, with no repeating horizontal banding.
  ctx.globalAlpha = .035;
  for (let i = 0; i < 1800; i++) {
    const r = 5 + rand() * 48;
    ctx.fillStyle = rand() > .5 ? '#f2e8d6' : '#524c43';
    ctx.beginPath(); ctx.ellipse(rand() * 1024, rand() * 1024, r, r * (.22 + rand() * .28), rand() * Math.PI, 0, Math.PI * 2); ctx.fill();
  }
  // Fine, broken mineral veins; low contrast keeps the material believable.
  ctx.globalAlpha = .055; ctx.lineWidth = 1.1;
  for (let i = 0; i < 18; i++) {
    ctx.beginPath();
    let x = rand() * 1024, y = rand() * 1024;
    ctx.moveTo(x, y);
    for (let k = 0; k < 18; k++) { x += (rand() - .5) * 80; y += 14 + rand() * 14; ctx.lineTo(x, y); }
    ctx.strokeStyle = i % 2 ? '#f2e4cd' : '#645d53'; ctx.stroke();
  }
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.anisotropy = renderer.capabilities.getMaxAnisotropy();
  return tex;
}

function makeWoodMap() {
  const c = document.createElement('canvas'); c.width = 512; c.height = 1024;
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#49382a'; ctx.fillRect(0, 0, c.width, c.height);
  let seed = 89127; const rand = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
  for (let i = 0; i < 420; i++) {
    const x = rand() * 512, w = 1 + rand() * 5;
    ctx.globalAlpha = .08 + rand() * .18;
    ctx.fillStyle = i % 3 ? '#c29c6b' : '#160f0a';
    ctx.fillRect(x, 0, w, 1024);
  }
  ctx.globalAlpha = .25;
  for (let i = 0; i < 24; i++) {
    const x = rand() * 512, y = rand() * 1024;
    ctx.beginPath(); ctx.ellipse(x, y, 6 + rand() * 16, 1.2 + rand() * 3, 0, 0, Math.PI * 2);
    ctx.strokeStyle = '#d1ac78'; ctx.stroke();
  }
  const tex = new THREE.CanvasTexture(c); tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping; tex.anisotropy = renderer.capabilities.getMaxAnisotropy();
  return tex;
}

const limestoneMap = makeStoneMap('travertine');
const darkStoneMap = makeStoneMap('basalt');
const woodMap = makeWoodMap();
const stone = new THREE.MeshStandardMaterial({ map: limestoneMap, color: 0xcfc3ad, roughness: .78, metalness: 0.015 });
const stoneLight = new THREE.MeshStandardMaterial({ map: limestoneMap, color: 0xe1d5c0, roughness: .72 });
const darkStone = new THREE.MeshStandardMaterial({ map: darkStoneMap, color: 0xaaa090, roughness: .72 });
const floorStone = new THREE.MeshStandardMaterial({ map: limestoneMap, color: 0xd8c8ad, roughness: .38, metalness: .025 });
const wood = new THREE.MeshStandardMaterial({ map: woodMap, color: 0xd1ad7f, roughness: .38, metalness: .04 });
const bronze = new THREE.MeshStandardMaterial({ color: 0x806344, metalness: .82, roughness: .27 });
const bronzeDark = new THREE.MeshStandardMaterial({ color: 0x3d3429, metalness: .72, roughness: .34 });
const glass = new THREE.MeshPhysicalMaterial({ color: 0xbac7c8, roughness: .12, metalness: .05, transmission: .12, transparent: true, opacity: .16, thickness: .2 });
const dark = new THREE.MeshStandardMaterial({ color: 0x171613, roughness: .95 });
const lamp = new THREE.MeshStandardMaterial({ color: 0xf3d79d, emissive: 0xffc777, emissiveIntensity: 1.35, roughness: .32 });
const white = new THREE.MeshStandardMaterial({ color: 0xf4ede1, roughness: .75 });
const textureLoader = new THREE.TextureLoader();
function applyPbrMaps(material, folder, normalScale = .3) {
  const load = (name, srgb = false) => {
    const map = textureLoader.load(`./assets/${folder}/${name}.jpg`);
    map.wrapS = map.wrapT = THREE.RepeatWrapping;
    map.anisotropy = renderer.capabilities.getMaxAnisotropy();
    if (srgb) map.colorSpace = THREE.SRGBColorSpace;
    return map;
  };
  material.map = load('albedo', true);
  material.normalMap = load('normal');
  material.normalScale.set(normalScale, normalScale);
  material.roughnessMap = load('roughness');
  material.aoMap = load('ao'); material.aoMapIntensity = .42;
  material.needsUpdate = true;
}
applyPbrMaps(stone, 'wall_plaster', .2);
applyPbrMaps(stoneLight, 'wall_plaster', .25);
applyPbrMaps(darkStone, 'wall_plaster', .2);
applyPbrMaps(floorStone, 'floor_marble', .2);
applyPbrMaps(wood, 'wood_walnut', .25);
const ceilingWood = new THREE.MeshStandardMaterial({ map: woodMap, color: 0xa5794d, roughness: .42, metalness: .02 });
applyPbrMaps(ceilingWood, 'wood_walnut', .22);

function uvAtArchitecturalScale(g, size, repeat = 1.2) {
  const p = g.attributes.position, n = g.attributes.normal, uv = g.attributes.uv;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
    const nx = Math.abs(n.getX(i)), ny = Math.abs(n.getY(i)), nz = Math.abs(n.getZ(i));
    if (ny >= nx && ny >= nz) uv.setXY(i, x / repeat, z / repeat);
    else if (nx >= nz) uv.setXY(i, z / repeat, y / repeat);
    else uv.setXY(i, x / repeat, y / repeat);
  }
  uv.needsUpdate = true;
  g.setAttribute('uv2', new THREE.BufferAttribute(new Float32Array(uv.array), 2));
}

function box(name, size, pos, mat, opts = {}) {
  const radius = Number(opts.bevel || 0);
  const g = radius > 0
    ? new RoundedBoxGeometry(size[0], size[1], size[2], 2, Math.min(radius, Math.min(...size) * .44))
    : new THREE.BoxGeometry(size[0], size[1], size[2], 1, 1, 1);
  if (opts.uv !== false) uvAtArchitecturalScale(g, size, opts.repeat || 1.25);
  const m = new THREE.Mesh(g, mat);
  m.name = name; m.position.set(pos[0], pos[1], pos[2]);
  m.castShadow = opts.castShadow ?? (size[0] > 4 && size[1] > 1 && size[2] > 4);
  m.receiveShadow = opts.receiveShadow !== false;
  if (opts.rotation) m.rotation.set(...opts.rotation);
  scene.add(m); return m;
}

function cylinder(name, radiusTop, radiusBottom, height, pos, mat, radial = 12) {
  const m = new THREE.Mesh(new THREE.CylinderGeometry(radiusTop, radiusBottom, height, radial, 1), mat);
  m.name = name; m.position.set(...pos); m.castShadow = true; m.receiveShadow = true; scene.add(m); return m;
}

function beam(name, a, b, width, depth, mat) {
  const mid = new THREE.Vector3().addVectors(a, b).multiplyScalar(.5);
  const d = new THREE.Vector3().subVectors(b, a);
  const m = box(name, [width, d.length(), depth], mid.toArray(), mat, { uv: false });
  m.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize());
  return m;
}

function torus(name, radius, tube, pos, mat) {
  const m = new THREE.Mesh(new THREE.TorusGeometry(radius, tube, 8, 128), mat);
  m.name = name; m.position.set(...pos); m.rotation.x = -Math.PI / 2; m.receiveShadow = true; scene.add(m); return m;
}

function floorTile(x, z, w, d, mat = floorStone) {
  box('travertine floor slab', [w - .012, .12, d - .012], [x, -.08, z], mat, { repeat: 1.5, bevel: .012 });
  box('recessed floor joint', [w, .008, .008], [x, -.012, z - d / 2], bronzeDark, { castShadow: false });
}

function mouldingRun(axis, start, end, y, z, depth, height, mat) {
  const length = Math.abs(end - start);
  if (axis === 'x') return box('profiled cornice', [length, height, depth], [(start + end) / 2, y, z], mat);
  return box('profiled cornice', [depth, height, length], [z, y, (start + end) / 2], mat);
}

function pilaster(x, z, h = 6.45, width = .92) {
  // Stone pier with a stepped plinth, shallow flutes and a layered capital.
  box('pier plinth', [width + .34, .42, .62], [x, .21, z], darkStone);
  box('plinth reveal', [width + .18, .055, .65], [x, .46, z], bronze);
  box('pilaster shaft', [width, h - 1.12, .43], [x, (h - .14) / 2, z], stoneLight);
  for (let i = -2; i <= 2; i++) {
    box('shallow fluting', [.028, h - 1.6, .018], [x + i * width * .16, (h - .22) / 2, z - .224], darkStone, { castShadow: false });
  }
  box('capital neck', [width + .14, .16, .51], [x, h - .72, z], bronzeDark);
  box('capital abacus lower', [width + .32, .15, .66], [x, h - .56, z], stoneLight);
  box('capital fascia', [width + .2, .08, .58], [x, h - .43, z], bronze);
  box('capital abacus upper', [width + .4, .18, .72], [x, h - .3, z], stoneLight);
  box('capital crown reveal', [width + .5, .065, .76], [x, h - .18, z], bronzeDark);
}

function wallPanel(x, y, z, w, h, face = -1, yaw = 0) {
  const sideWall = Math.abs(yaw) > 0.1;
  const center = sideWall ? [x + face * .03, y, z] : [x, y, z + face * .225];
  const rotate = [0, yaw, 0];
  const part = (name, size, offset, mat, castShadow = false) => {
    const p = sideWall ? [center[0] + offset[0] * Math.cos(yaw) + offset[2] * Math.sin(yaw), center[1] + offset[1], center[2] - offset[0] * Math.sin(yaw) + offset[2] * Math.cos(yaw)] : [center[0] + offset[0], center[1] + offset[1], center[2] + offset[2]];
    return box(name, size, p, mat, { castShadow, rotation: rotate });
  };
  part('recessed wall panel shadow', [w, h, .035], [0, 0, 0], bronzeDark);
  part('wall panel field', [w - .14, h - .16, .038], [0, 0, face * .026], wood);
  part('panel inner bead top', [w - .16, .022, .025], [0, h / 2 - .09, face * .05], bronze, true);
  part('panel inner bead bottom', [w - .16, .022, .025], [0, -h / 2 + .09, face * .05], bronze, true);
  part('panel inner bead left', [.022, h - .18, .025], [-w / 2 + .08, 0, face * .05], bronze, true);
  part('panel inner bead right', [.022, h - .18, .025], [w / 2 - .08, 0, face * .05], bronze, true);
}

function sconce(x, y, z, facing = -1) {
  box('sconce backplate', [.23, .62, .08], [x, y, z], bronzeDark);
  cylinder('sconce arm hub', .07, .07, .16, [x, y - .02, z + facing * .11], bronze, 12).rotation.x = Math.PI / 2;
  box('sconce light field', [.12, .35, .065], [x, y, z + facing * .16], lamp, { castShadow: false });
  box('sconce upper cap', [.2, .055, .12], [x, y + .24, z + facing * .15], bronze);
  box('sconce lower cap', [.2, .055, .12], [x, y - .24, z + facing * .15], bronze);
}

// Ground plane and stone floor, laid in architectural bays.
box('foundation', [43, .75, 43], [0, -.5, 5], darkStone);
for (let x = -20; x < 20; x += 2.4) for (let z = -15; z < 28; z += 2.4) floorTile(x + 1.2, z + 1.2, 2.4, 2.4);

// Decorative floor compass; it occupies the threshold to the grand stair.
torus('bronze compass outer', 3.95, .052, [0, .003, 13.8], bronze);
torus('bronze compass inner', 3.6, .018, [0, .006, 13.8], bronzeDark);
for (let i = 0; i < 32; i++) {
  const a = i * Math.PI * 2 / 32;
  const r = i % 4 === 0 ? 3.78 : 3.68;
  const m = box('compass tick', [i % 4 === 0 ? .08 : .035, .018, i % 4 === 0 ? .42 : .22], [Math.sin(a) * r, .012, 13.8 + Math.cos(a) * r], bronze, { castShadow: false, uv: false });
  m.rotation.y = a;
}

// Double-height central hall and side wings.
for (const side of [-1, 1]) {
  // The side openings are real cut-through portals, so the adjacent wings read
  // as connected rooms instead of black decals pasted on a solid wall.
  for (const [z0, z1] of [[-10, -.25], [3.25, 9.45], [12.95, 20]]) {
    box('side gallery wall pier', [1.0, 3.8, z1 - z0], [side * 14.0, 1.9, (z0 + z1) * .5], stone);
  }
  box('side gallery upper wall', [1.0, 9.4, 30], [side * 14.0, 8.5, 5], stone);
}
box('rear hall wall', [29, 13.2, .9], [0, 6.6, -9.5], stone);
box('entrance return wall', [29, 6.6, .8], [0, 3.3, 25.8], stone);
box('east wing floor extension', [12.4, .5, 27], [20.2, -.28, 4], darkStone);
box('west wing floor extension', [12.4, .5, 27], [-20.2, -.28, 4], darkStone);

// Monumental rear light wall: a fixed architectural element gives the arrival
// view a destination without inserting any exhibit content.
box('rear light wall reveal', [15.2, 7.2, .16], [0, 8.0, -8.97], bronzeDark);
box('rear light wall stone surround', [14.75, 6.78, .12], [0, 8.0, -8.82], stoneLight);
box('rear light wall inset', [12.9, 6.25, .08], [0, 8.0, -8.72], dark);
for (let i = -5; i <= 5; i++) {
  const x = i * 1.08;
  box('rear wall opal light fin', [.14, 5.7, .07], [x, 8.0, -8.64], lamp, { castShadow: false });
  box('rear wall bronze divider', [.026, 6.05, .035], [x + .52, 8.0, -8.61], bronze, { castShadow: false });
}
for (const y of [5.0, 11.0]) box('rear wall cross reveal', [13.1, .06, .05], [0, y, -8.6], bronze, { castShadow: false });

// Main wall rhythm: deep reveals, tall framed bays and stone pilasters.
for (const x of [-13.48, 13.48]) {
  for (const z of [-5.6, 6.3, 16.1]) {
    pilaster(x, z, 6.5, .82);
    wallPanel(x, 3.25, z + 2.2, 3.0, 4.35, x < 0 ? 1 : -1, x < 0 ? Math.PI / 2 : -Math.PI / 2);
  }
  mouldingRun('z', -10, 23.7, 6.42, x, .52, .22, stoneLight);
  mouldingRun('z', -10, 23.7, 6.2, x, .58, .08, bronzeDark);
  mouldingRun('z', -10, 23.7, .42, x, .42, .18, darkStone);
}

// Side portals into the wings: deep stone jambs and shadowed gallery beyond.
for (const side of [-1, 1]) {
  for (const z of [1.5, 11.2]) {
    const faceX = side * 13.48;
    for (const edge of [-1, 1]) {
      box('portal carved jamb', [.34, 4.08, .18], [faceX - side * .12, 2.02, z + edge * 1.76], stoneLight);
      box('portal bronze inner arris', [.36, 3.78, .045], [faceX - side * .30, 2.0, z + edge * 1.58], bronze);
    }
    box('portal carved head', [.34, .2, 3.7], [faceX - side * .12, 4.08, z], stoneLight);
    box('portal bronze head reveal', [.36, .045, 3.44], [faceX - side * .30, 3.94, z], bronze);
    box('portal threshold', [1.1, .1, 3.4], [side * 13.4, .04, z], bronze);
  }
  // Wing floor and a sequence of distant piers give the side portal genuine depth.
  box('wing corridor floor', [9.5, .16, 27], [side * 19.0, -.05, 5], stoneLight);
  box('wing corridor ceiling', [9.5, .24, 27], [side * 19.0, 4.0, 5], darkStone);
  box('wing end wall', [.5, 4.0, 27], [side * 24.0, 2.0, 5], stone);
  for (const z of [-4.6, 5.3, 15.4]) {
    pilaster(side * 23.55, z, 3.8, .45);
    box('wing corridor wall wash', [.05, 2.2, 2.5], [side * 23.68, 2.25, z + 3.3], lamp, { castShadow: false });
  }
}

// Upper gallery bridges and balcony structure around the central void.
box('upper gallery west slab', [9.5, .46, 26], [-9.1, 6.55, 7], stoneLight);
box('upper gallery east slab', [9.5, .46, 26], [9.1, 6.55, 7], stoneLight);
box('upper gallery north bridge', [10.5, .46, 1.6], [0, 6.55, -4.5], stoneLight);
for (const side of [-1, 1]) {
  const x = side * 4.45;
  box('balcony bronze cap rail', [.12, .09, 21.6], [x, 7.72, 7.4], bronze);
  for (let z = -2.7; z <= 17.3; z += 1.2) {
    box('laminated glass balustrade', [.035, .66, 1.12], [x, 7.33, z], glass, { castShadow: false });
    box('balustrade bronze shoe', [.08, .045, 1.14], [x, 7.0, z], bronzeDark, { castShadow: false });
    box('slim bronze balustrade post', [.075, .8, .075], [x, 7.36, z - .58], bronze);
  }
  for (const z of [-3.4, 18.2]) {
    box('balcony newel plinth', [.42, .2, .42], [x, 6.96, z], darkStone);
    box('balcony newel post', [.28, .9, .28], [x, 7.38, z], stoneLight);
    box('newel cap', [.42, .16, .42], [x, 7.92, z], bronze);
  }
}
// Cross-bridge railing at the far end of the atrium.
box('north gallery handrail', [10.0, .12, .14], [0, 7.72, -3.75], bronze);
box('north gallery glass guard', [9.6, .66, .035], [0, 7.33, -3.75], glass, { castShadow: false });
for (let x = -4.4; x <= 4.4; x += 1.25) box('north gallery bronze post', [.07, .8, .07], [x, 7.36, -3.75], bronze);

// Grand ceremonial stair: individually modelled treads, contrasting nosings,
// carved cheek walls and a bronze handrail. No placeholder/display objects.
const stairCount = 24, stairStartZ = 13.0, stairEndZ = 2.0, stairRise = 6.45;
const tread = (stairStartZ - stairEndZ) / stairCount, riser = stairRise / stairCount;
for (let i = 0; i < stairCount; i++) {
  const z = stairStartZ - tread * (i + .5);
  const y = riser * (i + .5);
  box('stair riser', [5.45, riser, tread], [0, y, z], stone, { castShadow: true });
  box('stair tread', [5.62, .11, tread + .08], [0, riser * i + .03, z], stoneLight, { bevel: .025, castShadow: true });
  box('bronze stair nosing', [5.58, .028, .075], [0, riser * i + .075, z - tread * .47], bronze, { castShadow: false, bevel: .008 });
  for (const side of [-1, 1]) {
    box('stair stringer shadow', [.42, riser + .12, tread + .04], [side * 2.82, y, z], darkStone, { castShadow: true });
  }
}
box('stair upper landing', [7.6, .34, 3.2], [0, 6.48, .85], stoneLight);
box('stair lower landing', [8.2, .34, 2.0], [0, .08, 14.0], darkStone);
for (const side of [-1, 1]) {
  const sx = side * 3.05;
  // Sloped balustrade wall and cap follow the stair pitch.
  const slope = Math.atan2(stairRise, stairStartZ - stairEndZ);
  const rail = box('glass stair balustrade', [.06, .94, 11.5], [sx, 3.27, 7.5], glass, { castShadow: false });
  rail.rotation.x = -slope;
  const hand = box('bronze stair handrail', [.16, .14, 12.0], [sx, 3.98, 7.5], bronze, { castShadow: true });
  hand.rotation.x = -slope;
  for (const z of [13.1, 2.1]) {
    const y = z > 7 ? .5 : 6.8;
    box('stair newel base', [.58, .28, .58], [sx, y, z], darkStone);
    box('stair newel shaft', [.34, .85, .34], [sx, y + .53, z], stoneLight);
    box('stair newel bronze cap', [.52, .16, .52], [sx, y + 1.02, z], bronze);
  }
}

// Ceiling coffers, skylight wells and high clerestory glass.
box('perimeter ceiling west', [8.4, .5, 26], [-9.2, 12.25, 6], dark);
box('perimeter ceiling east', [8.4, .5, 26], [9.2, 12.25, 6], dark);
for (const side of [-1, 1]) {
  for (let x = 5.5; x <= 13.0; x += .45) {
    box('smoked oak acoustic ceiling slat', [.12, .09, 25.2], [side * x, 11.98, 6.0], ceilingWood, { castShadow: false, repeat: .9, bevel: .012 });
  }
  box('ceiling bronze shadow reveal', [8.45, .035, .065], [side * 9.2, 12.0, -6.8], bronze, { castShadow: false });
}
box('skylight curb north', [10.8, .36, .44], [0, 12.5, -4.9], bronzeDark);
box('skylight curb south', [10.8, .36, .44], [0, 12.5, 17.0], bronzeDark);
box('skylight curb east', [.44, .36, 22.3], [5.2, 12.5, 6.05], bronzeDark);
box('skylight curb west', [.44, .36, 22.3], [-5.2, 12.5, 6.05], bronzeDark);
const skylight = box('diffuse skylight glass', [9.9, .08, 21.3], [0, 12.55, 6.05], glass, { castShadow: false });
skylight.material = new THREE.MeshPhysicalMaterial({ color: 0xc3cfce, roughness: .2, metalness: .05, transparent: true, opacity: .12, transmission: .22, thickness: .1, side: THREE.DoubleSide });
for (let z = -4.2; z <= 16.4; z += 3.4) box('skylight bronze mullion', [10.1, .12, .10], [0, 12.62, z], bronze, { castShadow: false });
for (let x = -4.5; x <= 4.5; x += 3.0) box('skylight bronze mullion', [.10, .12, 21.4], [x, 12.62, 6.05], bronze, { castShadow: false });

// A restrained monumental chandelier, designed as a luminous architectural
// object rather than a floating generic light bulb.
for (const p of [[-1.6, 11.7, 8.6], [1.6, 11.7, 8.6], [0, 11.7, 6.2]]) {
  beam('chandelier suspension', new THREE.Vector3(p[0], 12.1, p[2]), new THREE.Vector3(0, 10.1, 7.5), .035, .035, bronze);
}
for (const r of [1.8, 1.28, .65]) torus('chandelier bronze ring', r, .045, [0, 10.1 - (1.8 - r) * .28, 7.5], bronze);
for (let i = 0; i < 16; i++) {
  const a = i * Math.PI * 2 / 16, r = 1.8;
  cylinder('chandelier opal diffuser', .105, .13, .22, [Math.cos(a) * r, 9.84, 7.5 + Math.sin(a) * r], lamp, 12);
}

// Continuous cornices and wall lights establish a consistent, crafted scale.
for (const z of [-5.6, 1.2, 8.2, 15.2, 22.1]) {
  if (z > 20) continue;
  sconce(-13.35, 4.1, z, 1); sconce(13.35, 4.1, z, -1);
}
for (const z of [-8.7, -1.7, 5.3, 12.3, 19.3]) {
  wallPanel(-13.48, 8.75, z, 3.8, 2.5, 1, Math.PI / 2);
  wallPanel(13.48, 8.75, z, 3.8, 2.5, -1, -Math.PI / 2);
}

// Distant door portals add layered depth and make the side wings read as rooms.
for (const side of [-1, 1]) {
  for (const z of [0.8, 9.0, 17.0]) {
    box('distant doorway shadow', [.24, 3.4, 2.5], [side * 19.2, 1.7, z], dark);
    box('distant door leaf', [.12, 3.0, 2.1], [side * 19.0, 1.55, z], wood);
    box('distant door inset', [.04, 1.2, 1.15], [side * 18.91, 1.85, z], darkStone);
    box('distant door brass pull', [.055, .27, .07], [side * 18.86, 1.05, z + .62], bronze);
    for (const edge of [-1, 1]) box('distant door casing', [.26, 3.65, .14], [side * 19.28, 1.82, z + edge * 1.32], stoneLight);
  }
}

// Generated studio-sky environment for low-cost reflections and a soft ambient fill.
const envCanvas = document.createElement('canvas'); envCanvas.width = 1024; envCanvas.height = 512;
const ectx = envCanvas.getContext('2d');
const grad = ectx.createLinearGradient(0, 0, 0, 512);
grad.addColorStop(0, '#9ca7a9'); grad.addColorStop(.28, '#d4cfc1'); grad.addColorStop(.58, '#f2e2c7'); grad.addColorStop(1, '#71695c');
ectx.fillStyle = grad; ectx.fillRect(0, 0, 1024, 512);
for (const x of [190, 420, 680, 870]) { ectx.globalAlpha = .28; ectx.fillStyle = '#fff4d8'; ectx.fillRect(x, 35, 42, 360); }
const envTex = new THREE.CanvasTexture(envCanvas); envTex.mapping = THREE.EquirectangularReflectionMapping;
scene.environment = envTex;

scene.add(new THREE.HemisphereLight(0xe4e3df, 0x625747, .62));
const sun = new THREE.DirectionalLight(0xffe6c1, 2.3);
sun.position.set(-7, 15, 5); sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
sun.shadow.camera.left = -23; sun.shadow.camera.right = 23; sun.shadow.camera.top = 23; sun.shadow.camera.bottom = -24;
sun.shadow.bias = -0.00016; sun.shadow.normalBias = .028; sun.shadow.radius = 9;
scene.add(sun);

// Warm pools lift the corners; they do not cast shadows, keeping the runtime
// cost modest while preserving the baked-lighting look of the architectural study.
for (const [x, y, z, color, intensity, distance] of [
  [-11.5, 4.8, 7.0, 0xffd18c, 19, 18], [11.5, 4.8, 7.0, 0xffd18c, 19, 18],
  [0, 8.6, -5.2, 0xffe8c1, 16, 20], [-7.0, 8.0, 17.2, 0xffd8a2, 9, 14], [7.0, 8.0, 17.2, 0xffd8a2, 9, 14],
  [-7.0, 7.5, -6.2, 0xffd6a0, 7, 10], [7.0, 7.5, -6.2, 0xffd6a0, 7, 10],
  [-18.0, 3.2, 4.0, 0xffd6a0, 8, 12], [18.0, 3.2, 4.0, 0xffd6a0, 8, 12],
]) {
  const p = new THREE.PointLight(color, intensity, distance, 2); p.position.set(x, y, z); scene.add(p);
}

function resize() {
  camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix();
  renderer.setSize(innerWidth, innerHeight);
}
addEventListener('resize', resize);

renderer.setAnimationLoop(() => {
  controls.update();
  renderer.render(scene, camera);
});
