import React, { useEffect, useId, useRef } from 'react';

interface RubikCubeLogoProps {
  className?: string;
  size?: number;
  animated?: boolean;
  phase?: 'loop' | 'assemble';
  speed?: number;
  maxCycles?: number;
}

type Vec3 = [number, number, number];
type ColorKey = 'mint' | 'lavender' | 'grey' | 'inner';

interface FacePolygon {
  verts: [Vec3, Vec3, Vec3, Vec3];
  normal: Vec3;
  color: ColorKey;
}

interface Cubie3D {
  id: string;
  pos: [number, number, number];
  faces: FacePolygon[];
}

type MoveCode = 'R' | "U'" | "R'" | 'U';

interface MoveSpec {
  axis: 0 | 1 | 2;
  layer: 1;
  angle: number; // radians
}

// Coordenadas 3D del cubo 2x2x2:
// +Y = Superior (Menta), +Z = Izquierda-Frontal (Lavanda), +X = Derecha-Frontal (Gris Plomo)
// Algoritmo Sexy Move solicitado: R -> U' -> R' -> U
// Paso 0..3: Desarma con el inverso (U' -> R -> U -> R')
// Paso 4..7: Arma aplicando exactamente el Sexy Move (R -> U' -> R' -> U) hasta quedar 100% resuelto
const SEXY_MOVE_CYCLE: MoveCode[] = [
  "U'",
  'R',
  'U',
  "R'",
  'R',
  "U'",
  "R'",
  'U'
];

const MOVE_SPECS: Record<MoveCode, MoveSpec> = {
  // R (cara derecha +X gira 90° en sentido horario vista desde +X)
  R: { axis: 0, layer: 1, angle: -Math.PI / 2 },
  // R' (cara derecha +X gira 90° en sentido antihorario vista desde +X)
  "R'": { axis: 0, layer: 1, angle: Math.PI / 2 },
  // U' (cara superior +Y gira 90° en sentido antihorario vista desde +Y)
  "U'": { axis: 1, layer: 1, angle: Math.PI / 2 },
  // U (cara superior +Y gira 90° en sentido horario vista desde +Y)
  U: { axis: 1, layer: 1, angle: -Math.PI / 2 }
};

const createInitialSolvedCubies = (): Cubie3D[] => {
  const cubies: Cubie3D[] = [];
  const gap = 0.045;
  const minC = gap;
  const maxC = 1 - gap;

  for (const sx of [-1, 1] as const) {
    for (const sy of [-1, 1] as const) {
      for (const sz of [-1, 1] as const) {
        const x0 = sx === 1 ? minC : -maxC;
        const x1 = sx === 1 ? maxC : -minC;
        const y0 = sy === 1 ? minC : -maxC;
        const y1 = sy === 1 ? maxC : -minC;
        const z0 = sz === 1 ? minC : -maxC;
        const z1 = sz === 1 ? maxC : -minC;

        const faces: FacePolygon[] = [
          // +X (Cara Derecha: Gris Ratón Metalizado)
          {
            verts: [
              [x1, y0, z0],
              [x1, y1, z0],
              [x1, y1, z1],
              [x1, y0, z1]
            ],
            normal: [1, 0, 0],
            color: sx === 1 ? 'grey' : 'inner'
          },
          // -X (Cara Trasera-Izquierda)
          {
            verts: [
              [x0, y0, z1],
              [x0, y1, z1],
              [x0, y1, z0],
              [x0, y0, z0]
            ],
            normal: [-1, 0, 0],
            color: sx === -1 ? 'grey' : 'inner'
          },
          // +Y (Cara Superior: Menta Esmeralda Pastel)
          {
            verts: [
              [x0, y1, z0],
              [x1, y1, z0],
              [x1, y1, z1],
              [x0, y1, z1]
            ],
            normal: [0, 1, 0],
            color: sy === 1 ? 'mint' : 'inner'
          },
          // -Y (Cara Inferior)
          {
            verts: [
              [x0, y0, z1],
              [x1, y0, z1],
              [x1, y0, z0],
              [x0, y0, z0]
            ],
            normal: [0, -1, 0],
            color: sy === -1 ? 'mint' : 'inner'
          },
          // +Z (Cara Izquierda-Frontal: Lavanda Pastel)
          {
            verts: [
              [x0, y0, z1],
              [x0, y1, z1],
              [x1, y1, z1],
              [x1, y0, z1]
            ],
            normal: [0, 0, 1],
            color: sz === 1 ? 'lavender' : 'inner'
          },
          // -Z (Cara Trasera-Derecha)
          {
            verts: [
              [x1, y0, z0],
              [x1, y1, z0],
              [x0, y1, z0],
              [x0, y0, z0]
            ],
            normal: [0, 0, -1],
            color: sz === -1 ? 'lavender' : 'inner'
          }
        ];

        cubies.push({
          id: `c_${sx}_${sy}_${sz}`,
          pos: [sx, sy, sz],
          faces
        });
      }
    }
  }
  return cubies;
};

const rotateVec3 = (v: Vec3, axis: 0 | 1 | 2, angle: number): Vec3 => {
  const c = Math.cos(angle);
  const s = Math.sin(angle);
  const [x, y, z] = v;
  if (axis === 0) {
    return [x, y * c - z * s, y * s + z * c];
  }
  if (axis === 1) {
    return [x * c + z * s, y, -x * s + z * c];
  }
  return [x * c - y * s, x * s + y * c, z];
};

const snapToRightAngle = (v: Vec3): Vec3 => [
  Math.round(v[0] * 10000) / 10000,
  Math.round(v[1] * 10000) / 10000,
  Math.round(v[2] * 10000) / 10000
];

// Proyección isométrica idéntica al logotipo original de SmartLex (viewBox 0 0 64 64)
const projectIso = (v: Vec3): [number, number] => {
  const [x, y, z] = v;
  const px = 32 + 11.25 * (x - z);
  const py = 31.8 + 6.5 * (x + z) - 12.8 * y;
  return [px, py];
};

// Vector hacia la cámara isométrica (+X, +Y, +Z)
const VIEW_DIR: Vec3 = [0.57735, 0.57735, 0.57735];

const easeInOutCubic = (t: number): number =>
  t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;

export const RubikCubeLogo: React.FC<RubikCubeLogoProps> = ({
  className = 'w-9 h-9',
  size = 36,
  animated = false,
  phase = 'loop',
  speed = 1,
  maxCycles
}) => {
  const rawUid = useId().replace(/[^a-zA-Z0-9_-]/g, '');
  const topGradId = `faceTopMint_${rawUid}`;
  const leftGradId = `faceLeftLavender_${rawUid}`;
  const rightGradId = `faceRightMouseGrey_${rawUid}`;
  const glowFilterId = `rubikSolvedGlow_${rawUid}`;

  const polygonsGroupRef = useRef<SVGGElement | null>(null);
  const phaseRef = useRef(phase);
  phaseRef.current = phase;

  useEffect(() => {
    if (!animated) return;
    const groupEl = polygonsGroupRef.current;
    if (!groupEl) return;

    const safeSpeed = speed > 0 ? speed : 1;
    const fillByColor: Record<ColorKey, string> = {
      mint: `url(#${topGradId})`,
      lavender: `url(#${leftGradId})`,
      grey: `url(#${rightGradId})`,
      inner: '#181A20'
    };

    let rafId = 0;
    let cubies = createInitialSolvedCubies();
    let stepIndex = 0;
    let completedCycles = 0;
    let moveStartTime = performance.now();
    let pauseUntil = 0;
    const MOVE_DURATION_MS = Math.round(250 / safeSpeed);
    const CYCLE_PAUSE_MS = Math.round(220 / safeSpeed);

    // Pre-crear 24 nodos <polygon> reutilizables para renderizar a 60fps sin re-renders de React
    const pool: SVGPolygonElement[] = [];
    groupEl.innerHTML = '';
    for (let i = 0; i < 28; i++) {
      const poly = document.createElementNS('http://www.w3.org/2000/svg', 'polygon');
      poly.setAttribute('stroke', '#000000');
      poly.setAttribute('stroke-width', '0.8');
      poly.setAttribute('stroke-linejoin', 'round');
      poly.style.display = 'none';
      groupEl.appendChild(poly);
      pool.push(poly);
    }

    const renderFrame = (activeSpec: MoveSpec | null, currentAngle: number) => {
      const drawList: Array<{
        depth: number;
        points: string;
        fill: string;
      }> = [];

      for (const cubie of cubies) {
        const isTurning =
          activeSpec !== null && cubie.pos[activeSpec.axis] === activeSpec.layer;

        for (const face of cubie.faces) {
          const normal = isTurning && activeSpec
            ? rotateVec3(face.normal, activeSpec.axis, currentAngle)
            : face.normal;

          // Back-face culling respecto a la cámara isométrica
          const dot =
            normal[0] * VIEW_DIR[0] +
            normal[1] * VIEW_DIR[1] +
            normal[2] * VIEW_DIR[2];

          if (dot <= 0.03) continue;

          const transformedVerts = face.verts.map(v =>
            isTurning && activeSpec
              ? rotateVec3(v, activeSpec.axis, currentAngle)
              : v
          );

          // Profundidad media a lo largo del eje de cámara para el algoritmo del pintor (Z-sorting)
          let cx = 0;
          let cy = 0;
          let cz = 0;
          const pts: string[] = [];

          for (const tv of transformedVerts) {
            cx += tv[0];
            cy += tv[1];
            cz += tv[2];
            const [px, py] = projectIso(tv);
            pts.push(`${px.toFixed(2)},${py.toFixed(2)}`);
          }

          const depth = cx + cy + cz;
          drawList.push({
            depth,
            points: pts.join(' '),
            fill: fillByColor[face.color]
          });
        }
      }

      // Ordenar de atrás hacia adelante
      drawList.sort((a, b) => a.depth - b.depth);

      for (let i = 0; i < pool.length; i++) {
        const poly = pool[i];
        if (i < drawList.length) {
          const item = drawList[i];
          poly.setAttribute('points', item.points);
          poly.setAttribute('fill', item.fill);
          poly.style.display = '';
        } else {
          poly.style.display = 'none';
        }
      }
    };

    const applyPermanentMove = (spec: MoveSpec) => {
      cubies = cubies.map(c => {
        if (c.pos[spec.axis] !== spec.layer) return c;
        const newPos = rotateVec3(c.pos, spec.axis, spec.angle);
        const snappedPos: [number, number, number] = [
          Math.round(newPos[0]) as -1 | 1,
          Math.round(newPos[1]) as -1 | 1,
          Math.round(newPos[2]) as -1 | 1
        ];
        const newFaces: FacePolygon[] = c.faces.map(f => ({
          ...f,
          verts: f.verts.map(v => snapToRightAngle(rotateVec3(v, spec.axis, spec.angle))) as [
            Vec3,
            Vec3,
            Vec3,
            Vec3
          ],
          normal: snapToRightAngle(rotateVec3(f.normal, spec.axis, spec.angle))
        }));
        return {
          ...c,
          pos: snappedPos,
          faces: newFaces
        };
      });
    };

    const tick = (now: number) => {
      if (pauseUntil > 0) {
        if (now < pauseUntil) {
          renderFrame(null, 0);
          rafId = requestAnimationFrame(tick);
          return;
        }
        pauseUntil = 0;
        moveStartTime = now;
      }

      // Cuando pasa a 'assemble' y ya completó el ciclo armado (stepIndex === 0), mantener el cubo armado fijo
      if (phaseRef.current === 'assemble' && stepIndex === 0) {
        cubies = createInitialSolvedCubies();
        renderFrame(null, 0);
        return;
      }

      const moveCode = SEXY_MOVE_CYCLE[stepIndex];
      const spec = MOVE_SPECS[moveCode];
      const duration = phaseRef.current === 'assemble' ? 115 : MOVE_DURATION_MS;
      const elapsed = now - moveStartTime;
      const rawT = Math.min(1, Math.max(0, elapsed / duration));
      const easedT = easeInOutCubic(rawT);

      if (rawT < 1) {
        renderFrame(spec, spec.angle * easedT);
      } else {
        applyPermanentMove(spec);
        stepIndex = (stepIndex + 1) % SEXY_MOVE_CYCLE.length;
        moveStartTime = now;

        // Pausa breve cada 4 movimientos (tras R U' R' U y al volver al estado armado)
        if (stepIndex === 0 || stepIndex === 4) {
          if (stepIndex === 0) {
            completedCycles += 1;
            if (
              phaseRef.current === 'assemble' ||
              (typeof maxCycles === 'number' && maxCycles > 0 && completedCycles >= maxCycles)
            ) {
              cubies = createInitialSolvedCubies();
              renderFrame(null, 0);
              return;
            }
          }
          if (phaseRef.current !== 'assemble') {
            pauseUntil = now + CYCLE_PAUSE_MS;
          }
        }
        renderFrame(null, 0);
      }

      rafId = requestAnimationFrame(tick);
    };

    rafId = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(rafId);
  }, [animated, speed, maxCycles, topGradId, leftGradId, rightGradId]);

  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 64 64"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={`${className} ${animated ? 'overflow-visible' : ''}`}
    >
      <defs>
        {/* CARA SUPERIOR: Menta Esmeralda Pastel Metalizado */}
        <linearGradient id={topGradId} x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" stopColor="#E6FFFA" />
          <stop offset="40%" stopColor="#A7F3D0" />
          <stop offset="80%" stopColor="#6EE7B7" />
          <stop offset="100%" stopColor="#34D399" />
        </linearGradient>

        {/* CARA IZQUIERDA: Lavanda / Lila Pastel Metalizado */}
        <linearGradient id={leftGradId} x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" stopColor="#F5F3FF" />
          <stop offset="40%" stopColor="#DDD6FE" />
          <stop offset="80%" stopColor="#C4B5FD" />
          <stop offset="100%" stopColor="#A78BFA" />
        </linearGradient>

        {/* CARA DERECHA: Gris Ratón Metalizado Oscuro */}
        <linearGradient id={rightGradId} x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" stopColor="#767B85" />
          <stop offset="35%" stopColor="#585D66" />
          <stop offset="75%" stopColor="#3E4249" />
          <stop offset="100%" stopColor="#2A2D33" />
        </linearGradient>

        {/* Sombra suave de base */}
        <filter id={glowFilterId} x="-20%" y="-20%" width="140%" height="140%">
          <feDropShadow dx="0" dy="2" stdDeviation="2.5" floodColor="#000000" floodOpacity="0.35" />
        </filter>
      </defs>

      {animated ? (
        <g ref={polygonsGroupRef} filter={`url(#${glowFilterId})`} />
      ) : (
        <g filter={`url(#${glowFilterId})`}>
          {/* CARA SUPERIOR: 4 bloques Menta Pastel Metalizado (Cubo Armado) */}
          <path
            d="M32 6 L42.5 12 L32 18 L21.5 12 Z"
            fill={`url(#${topGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M43.5 12.6 L54 18.6 L43.5 24.6 L33 18.6 Z"
            fill={`url(#${topGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M20.5 12.6 L31 18.6 L20.5 24.6 L10 18.6 Z"
            fill={`url(#${topGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M32 19.2 L42.5 25.2 L32 31.2 L21.5 25.2 Z"
            fill={`url(#${topGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />

          {/* CARA IZQUIERDA: 4 bloques Lavanda Pastel Metalizado (Cubo Armado) */}
          <path
            d="M9.5 19.5 L20 25.5 V37.5 L9.5 31.5 Z"
            fill={`url(#${leftGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M21 26.1 L31.5 32.1 V44.1 L21 38.1 Z"
            fill={`url(#${leftGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M9.5 32.5 L20 38.5 V50.5 L9.5 44.5 Z"
            fill={`url(#${leftGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M21 39.1 L31.5 45.1 V57.1 L21 51.1 Z"
            fill={`url(#${leftGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />

          {/* CARA DERECHA: 4 bloques Gris Ratón Metalizado Oscuro (Cubo Armado) */}
          <path
            d="M32.5 32.1 L43 26.1 V38.1 L32.5 44.1 Z"
            fill={`url(#${rightGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M44 25.5 L54.5 19.5 V31.5 L44 37.5 Z"
            fill={`url(#${rightGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M32.5 45.1 L43 39.1 V51.1 L32.5 57.1 Z"
            fill={`url(#${rightGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
          <path
            d="M44 38.5 L54.5 32.5 V44.5 L44 50.5 Z"
            fill={`url(#${rightGradId})`}
            stroke="#000000"
            strokeWidth="0.8"
            strokeLinejoin="round"
          />
        </g>
      )}
    </svg>
  );
};
