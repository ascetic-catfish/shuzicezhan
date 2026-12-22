"use client";

import { Suspense, useEffect, useRef } from "react";
import { Canvas } from "@react-three/fiber";
import { ContactShadows, Environment, Html, Lightformer, OrbitControls } from "@react-three/drei";
import * as THREE from "three";
import ErrorBoundary from "./ErrorBoundary";
import { ModelOnPedestal } from "./model/ModelOnPedestal";

function ModelLoading() {
  return (
    <Html center>
      <div className="flex items-center gap-2 rounded-full border border-white/10 bg-black/60 px-3 py-1.5 text-[12px] text-white/75 backdrop-blur">
        <span className="h-3.5 w-3.5 animate-spin rounded-full border-2 border-white/25 border-t-white/80" /> 正在加载 3D 模型…
      </div>
    </Html>
  );
}

function SceneReady({ onLoaded }: { onLoaded?: () => void }) {
  const callback = useRef(onLoaded);
  callback.current = onLoaded;
  useEffect(() => {
    callback.current?.();
  }, []);
  return null;
}

function ModelMissing() {
  return (
    <group>
      <mesh position={[0, 0.7, 0]}>
        <icosahedronGeometry args={[0.45, 1]} />
        <meshStandardMaterial color="#9d8d78" roughness={0.5} wireframe />
      </mesh>
      <Html center position={[0, 0.7, 0]}>
        <div className="rounded-full border border-white/10 bg-black/60 px-3 py-1.5 text-[12px] text-white/65">模型暂不可用，可继续浏览图片</div>
      </Html>
    </group>
  );
}

export default function ModelViewerCanvas({
  url,
  resetKey,
  normalizeInferredMaterial = false,
  onLoaded,
}: {
  url: string;
  resetKey: number;
  normalizeInferredMaterial?: boolean;
  onLoaded?: () => void;
}) {
  return (
    <Canvas
      key={resetKey}
      shadows
      camera={{ position: [1.85, 1.32, 2.25], fov: 40, near: 0.01, far: 60 }}
      dpr={[1, 1.7]}
      gl={{ antialias: true, toneMapping: THREE.ACESFilmicToneMapping }}
      onCreated={({ gl }) => {
        gl.outputColorSpace = THREE.SRGBColorSpace;
        gl.toneMappingExposure = 1.02;
      }}
    >
      <color attach="background" args={["#141210"]} />
      <fog attach="fog" args={["#141210", 4.2, 10]} />
      <ambientLight intensity={0.38} />
      <hemisphereLight args={["#fff1da", "#2c2219", 0.55]} />
      <spotLight
        position={[2.4, 5.2, 3.2]}
        angle={0.5}
        penumbra={0.8}
        intensity={42}
        distance={14}
        color="#fff1d8"
        castShadow
        shadow-mapSize-width={1024}
        shadow-mapSize-height={1024}
      />
      <pointLight position={[-2.4, 2.0, -1.8]} intensity={9} distance={8} decay={2} color="#c9a17a" />
      <pointLight position={[2.2, 1.1, -2.4]} intensity={5} distance={7} decay={2} color="#8fb6b1" />

      <Environment resolution={128} frames={1} environmentIntensity={0.55}>
        <Lightformer form="rect" intensity={1.6} color="#fff4e2" position={[0, 4, 0]} rotation={[Math.PI / 2, 0, 0]} scale={[8, 8, 1]} />
        <Lightformer form="rect" intensity={0.8} color="#d8c2a5" position={[-4, 2, 1]} rotation={[0, Math.PI / 2, 0]} scale={[4, 4, 1]} />
        <Lightformer form="circle" intensity={0.7} color="#8fb6b1" position={[3.5, 1.5, -1]} rotation={[0, -Math.PI / 3, 0]} scale={[3, 3, 1]} />
      </Environment>

      <Suspense fallback={<ModelLoading />}>
        <ErrorBoundary
          fallback={
            <>
              <ModelMissing />
              <SceneReady onLoaded={onLoaded} />
            </>
          }
        >
          <group position={[0, 0, 0]}>
            <ModelOnPedestal url={url} scaleTo={1.5} normalizeInferredMaterial={normalizeInferredMaterial} />
          </group>
          <SceneReady onLoaded={onLoaded} />
        </ErrorBoundary>
      </Suspense>

      {/* no physical pedestal: model floats above a soft contact shadow */}
      <ContactShadows position={[0, 0.005, 0]} opacity={0.5} scale={4} blur={2.4} far={2.4} resolution={512} frames={1} color="#000000" />

      <OrbitControls
        makeDefault
        enablePan={false}
        enableDamping
        dampingFactor={0.08}
        target={[0, 0.72, 0]}
        minDistance={1.15}
        maxDistance={5.4}
        minPolarAngle={Math.PI * 0.16}
        maxPolarAngle={Math.PI * 0.58}
      />
    </Canvas>
  );
}
