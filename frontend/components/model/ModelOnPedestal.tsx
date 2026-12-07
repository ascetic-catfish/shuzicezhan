"use client";

import { useMemo, useRef } from "react";
import { useFrame } from "@react-three/fiber";
import { useGLTF } from "@react-three/drei";
import * as THREE from "three";
import { assetUrl } from "@/lib/api";

function convertInferredVertexColors(geometry: THREE.BufferGeometry): THREE.BufferGeometry {
  const source = geometry.getAttribute("color");
  if (!source) return geometry;

  const nextGeometry = geometry.clone();
  const itemSize = source.itemSize;
  const converted = new THREE.Float32BufferAttribute(source.count * itemSize, itemSize);
  const color = new THREE.Color();

  for (let index = 0; index < source.count; index += 1) {
    color.setRGB(source.getX(index), source.getY(index), source.getZ(index), THREE.SRGBColorSpace);
    converted.setXYZ(index, color.r, color.g, color.b);
    if (itemSize === 4) converted.setW(index, source.getW(index));
  }

  converted.needsUpdate = true;
  nextGeometry.setAttribute("color", converted);
  return nextGeometry;
}

interface ModelProps {
  url: string;
  autoRotate?: boolean;
  scaleTo?: number;
  normalizeInferredMaterial?: boolean;
  /**
   * Extra lift (world units) applied on top of the bounding-box floor so the
   * model hovers slightly above the pedestal instead of touching / clipping
   * into it. Bounding-box minima from Box3.setFromObject can be slightly off
   * for loose or open geometry, which made some models look buried in the
   * pedestal when inspected from shallow angles.
   */
  hover?: number;
}

export function ModelOnPedestal({
  url,
  autoRotate = false,
  scaleTo = 1.05,
  normalizeInferredMaterial = false,
  hover = 0.05,
}: ModelProps) {
  const { scene } = useGLTF(assetUrl(url));
  const group = useRef<THREE.Group>(null);
  const prepared = useMemo(() => {
    const clone = scene.clone(true);
    clone.traverse((child) => {
      if ((child as THREE.Mesh).isMesh) {
        child.castShadow = true;
        child.receiveShadow = true;
        const mesh = child as THREE.Mesh;
        // AI-inferred / trimesh exports ship POSITION + COLOR_0 only, with inverted
        // triangle winding. GLTFLoader then forces flat shading and we force
        // FrontSide below, so the reversed faces are culled and the model reads
        // black once it is turned away from a light. Generate normals and shade
        // both faces for those meshes only; well-formed assets are untouched.
        let generatedNormals = false;
        if (!mesh.geometry.getAttribute("normal")) {
          mesh.geometry.computeVertexNormals();
          generatedNormals = true;
        }
        if (normalizeInferredMaterial) {
          mesh.geometry = convertInferredVertexColors(mesh.geometry);
        }
        if (mesh.material) {
          const materials = Array.isArray(mesh.material) ? mesh.material : [mesh.material];
          const preparedMaterials = materials.map((material) => {
            const next = normalizeInferredMaterial ? material.clone() : material;
            next.side = generatedNormals ? THREE.DoubleSide : THREE.FrontSide;
            if (generatedNormals) {
              (next as THREE.MeshStandardMaterial).flatShading = false;
            }
            if (normalizeInferredMaterial && (next as THREE.MeshStandardMaterial).isMeshStandardMaterial) {
              const standard = next as THREE.MeshStandardMaterial;
              standard.color.setScalar(1);
              standard.metalness = 0;
              standard.roughness = 0.9;
            } else if (
              mesh.geometry.getAttribute("color") &&
              (next as THREE.MeshStandardMaterial).isMeshStandardMaterial
            ) {
              const standard = next as THREE.MeshStandardMaterial;
              // Some AI exports ship color-only meshes without an explicit glTF material.
              // GLTFLoader then applies metalness=1, which renders nearly black without an env map.
              if (standard.metalness === 1 && standard.roughness === 1 && !standard.map) {
                standard.color.setScalar(1);
                standard.metalness = 0;
                standard.roughness = 0.9;
              }
            }
            next.needsUpdate = true;
            return next;
          });
          mesh.material = Array.isArray(mesh.material) ? preparedMaterials : preparedMaterials[0];
        }
      }
    });
    const box = new THREE.Box3().setFromObject(clone);
    const size = new THREE.Vector3();
    const center = new THREE.Vector3();
    box.getSize(size);
    box.getCenter(center);
    const maxDimension = Math.max(size.x, size.y, size.z) || 1;
    const scale = scaleTo / maxDimension;
    return { clone, scale, center, minY: box.min.y, hover };
  }, [hover, normalizeInferredMaterial, scene, scaleTo]);

  useFrame((_, delta) => {
    if (group.current && autoRotate) group.current.rotation.y += delta * 0.18;
  });

  return (
    <group ref={group}>
      <primitive
        object={prepared.clone}
        scale={prepared.scale}
        position={[-prepared.center.x * prepared.scale, -prepared.minY * prepared.scale + prepared.hover, -prepared.center.z * prepared.scale]}
      />
    </group>
  );
}

export function ModelPlaceholder() {
  return (
    <group>
      <mesh position={[0, 0.28, 0]}>
        <icosahedronGeometry args={[0.3, 1]} />
        <meshStandardMaterial color="#9d8266" roughness={0.7} wireframe />
      </mesh>
    </group>
  );
}
