#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Gate3「博物馆纪实」CC0 程序化音频生成器
==========================================

用 Python 标准库（wave / json / hashlib）+ numpy 程序化合成 Gate3 “博物馆纪实”
所需的全部音频资产，并生成机器可读清单、中文说明与 CC0 声明，最后从磁盘复测验收。

默认输出目录：godot/assets/audio/gate3/
  - ambient_museum_loop.wav     40 s / 48 kHz / 16-bit PCM / stereo 无缝循环馆内底噪
  - footstep_stone_01.wav       48 kHz / 16-bit PCM / mono 石质地面轻脚步（共 6 条差异）
  - ... footstep_stone_06.wav
  - MANIFEST.json               每文件生成参数（seed/采样率/时长/目标电平）+ 实测指标 + sha256
  - README.md                   中文用途 / 循环方式 / 格式 / 响度（由实测数据生成）
  - LICENSE_CC0.txt             中英双语 CC0-1.0 声明

设计要点
--------
1. 环境底噪采用“频域周期化合成”：所有噪声床直接以随机相位在 40 s 循环周期内做
   IFFT（天然周期），低频正弦与慢速 LFO 均取整数圈数，远处建筑事件及其混响尾音
   按环绕（wrap）方式写入缓冲，因此整段在样本级严格周期，循环接缝天然连续，
   不需要也**没有**使用交叉淡化拼接。
2. 全部声音为解析式合成：无第三方采样、无录音、无音乐、无人声、无联网依赖。
3. 同一 numpy 版本 + 固定 seed 重复运行可得到字节级一致的 WAV
   （sha256 记录在 MANIFEST.json，可用 `--verify-only` 复核）。
4. `--verify-only` 只读取已写盘文件并复测（时长/采样率/通道/峰值/RMS/循环接缝/
   结尾衰减/sha256/文档齐全），任何一项失败以退出码 2 结束。

用法
----
  D:\\szcz\\.venv\\Scripts\\python.exe scripts\\generate_gate3_audio.py
  D:\\szcz\\.venv\\Scripts\\python.exe scripts\\generate_gate3_audio.py --verify-only
  D:\\szcz\\.venv\\Scripts\\python.exe scripts\\generate_gate3_audio.py --out-dir <目录>
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import platform
import sys
import wave
from dataclasses import dataclass
from pathlib import Path

import numpy as np

# ============================================================
# 0. 全局常量
# ============================================================

PROJECT_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUT_DIR = PROJECT_ROOT / "godot" / "assets" / "audio" / "gate3"

SAMPLE_RATE = 48_000
BIT_DEPTH = 16
INT16_SCALE = 32767.0     # 写盘量化用的满量程（正半轴）
FULL_SCALE = 32768.0      # 分析 dBFS 用的满量程参考（负半轴，保守）
MASTER_SEED = 20260714
GENERATOR_VERSION = 1
MANIFEST_SCHEMA = "gate3-audio-manifest/1"

AMBIENT_FILENAME = "ambient_museum_loop.wav"
FOOTSTEP_FILENAMES = tuple(f"footstep_stone_{i:02d}.wav" for i in range(1, 7))
MANIFEST_FILENAME = "MANIFEST.json"
README_FILENAME = "README.md"
LICENSE_FILENAME = "LICENSE_CC0.txt"

# 环境底噪合成参数（全部写进 MANIFEST，便于复现）
AMBIENT_SPEC = {
    "seed": 20260714,
    "seconds": 40.0,
    "rms_target_dbfs": -26.0,
    "peak_target_dbfs": -6.7,
}

# 远处建筑事件：sparse、低音量，末尾事件与其混响尾按环绕方式写入 40 s 缓冲。
# relative_peak 是相对全曲最大事件（thud @ 11.7 s，最终归一到 peak_target_dbfs）。
AMBIENT_EVENTS = (
    {"kind": "creak", "at_s": 6.4, "duration_s": 1.35, "relative_peak": 0.26, "f0_hz": 92.0},
    {"kind": "thud", "at_s": 11.7, "duration_s": 0.22, "relative_peak": 1.00},
    {"kind": "creak", "at_s": 22.9, "duration_s": 1.05, "relative_peak": 0.19, "f0_hz": 118.0},
    {"kind": "creak", "at_s": 30.6, "duration_s": 0.85, "relative_peak": 0.14, "f0_hz": 76.0},
    {"kind": "thud", "at_s": 34.2, "duration_s": 0.18, "relative_peak": 0.42},
)


# ============================================================
# 1. 通用数值 / 频谱工具
# ============================================================

def _db_to_lin(db: float) -> float:
    """dBFS -> 线性幅度（1.0 = 满量程）。"""
    return 10.0 ** (db / 20.0)


def _lin_to_db(x: float, floor: float = 1e-12) -> float:
    """线性幅度 -> dBFS。"""
    return 20.0 * math.log10(max(float(x), floor))


def _rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(np.square(x, dtype=np.float64))))


def _normalize_peak(x: np.ndarray, target: float = 1.0) -> np.ndarray:
    peak = float(np.max(np.abs(x)))
    if peak <= 1e-15:
        raise RuntimeError("信号峰值为 0，无法归一化")
    return x * (target / peak)


def _normalize_rms(x: np.ndarray, target: float = 1.0) -> np.ndarray:
    r = _rms(x)
    if r <= 1e-15:
        raise RuntimeError("信号 RMS 为 0，无法归一化")
    return x * (target / r)


def log_gauss(freqs: np.ndarray, center_hz: float, width_octaves: float) -> np.ndarray:
    """对数频率轴上的高斯带通形状（用于确定性的随机噪声频谱塑形）。"""
    f = np.maximum(freqs, 1e-9)
    return np.exp(-0.5 * (np.log2(f / float(center_hz)) / float(width_octaves)) ** 2)


def lowpass_shape(freqs: np.ndarray, cutoff_hz: float, order: int = 4) -> np.ndarray:
    f = np.maximum(freqs, 1e-9)
    return 1.0 / (1.0 + (f / float(cutoff_hz)) ** order)


def highpass_shape(freqs: np.ndarray, cutoff_hz: float, order: int = 4) -> np.ndarray:
    f = np.maximum(freqs, 1e-9)
    return (f ** order) / (f ** order + float(cutoff_hz) ** order)


def band_shape(freqs: np.ndarray, low_hz: float, high_hz: float, order: int = 2) -> np.ndarray:
    return highpass_shape(freqs, low_hz, order) * lowpass_shape(freqs, high_hz, order)


def spectral_filter(x: np.ndarray, shape_fn) -> np.ndarray:
    """用解析频率响应对整段信号做零相位滤波（FFT 实现，无需 scipy）。"""
    n = x.shape[0]
    freqs = np.fft.rfftfreq(n, d=1.0 / SAMPLE_RATE)
    spec = np.fft.rfft(x)
    spec *= shape_fn(freqs)
    return np.fft.irfft(spec, n=n)


def fft_convolve(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    """线性卷积（FFT 实现；scipy 不在本环境依赖内）。"""
    if a.size == 0 or b.size == 0:
        return np.zeros(0, dtype=np.float64)
    n = a.size + b.size - 1
    nfft = 1 << (n - 1).bit_length()
    spec = np.fft.rfft(a, nfft) * np.fft.rfft(b, nfft)
    return np.fft.irfft(spec, nfft)[:n]


def add_wrapped(dst: np.ndarray, seg: np.ndarray, start_sample: int) -> None:
    """把 seg 从 start_sample 起环绕写入 dst（超出末尾的部分写回开头）。

    这是保证“事件 + 混响尾”不破坏循环周期的关键：等价于把事件按循环长度做周期延拓。
    """
    n = dst.shape[0]
    seg = np.asarray(seg, dtype=np.float64)
    if seg.size == 0:
        return
    if seg.size > n:
        seg = seg[:n]
    s = int(start_sample) % n
    end = s + seg.size
    if end <= n:
        dst[s:end] += seg
    else:
        head = n - s
        dst[s:] += seg[:head]
        dst[: end - n] += seg[head:]


def attack_decay_env(t: np.ndarray, attack_s: float, tau_s: float, hold_s: float = 0.0) -> np.ndarray:
    """平滑起音 + 指数衰减包络（t<0 部分为 0，因此可在延迟后使用）。"""
    t = np.asarray(t, dtype=np.float64)
    t_pos = np.maximum(t, 0.0)
    att = 1.0 - np.exp(-t_pos / max(float(attack_s), 1e-6))
    dec = np.exp(-np.maximum(t_pos - float(hold_s), 0.0) / max(float(tau_s), 1e-9))
    return att * dec


def apply_fades(x: np.ndarray, fade_in_samples: int, fade_out_samples: int) -> np.ndarray:
    """sin^2 淡入 / cos^2 淡出；淡出后最后一个样本严格为 0（避免咔哒声）。"""
    n = x.shape[0]
    fi = int(min(max(fade_in_samples, 0), n // 2))
    fo = int(min(max(fade_out_samples, 0), n // 2))
    if fi >= 2:
        t = np.arange(fi, dtype=np.float64) / (fi - 1)
        w = np.sin(0.5 * np.pi * t) ** 2
        if x.ndim == 1:
            x[:fi] *= w
        else:
            x[:fi] *= w[:, None]
    if fo >= 2:
        t = np.arange(fo, dtype=np.float64) / (fo - 1)
        w = np.cos(0.5 * np.pi * t) ** 2
        if x.ndim == 1:
            x[-fo:] *= w
        else:
            x[-fo:] *= w[:, None]
    return x


def periodic_noise(n: int, rng: np.random.Generator, shape_fn, normalize: str = "rms") -> np.ndarray:
    """生成长度 n、频谱按 shape_fn 塑形、随机相位的噪声；结果以 n 为周期严格周期。

    关键点：频域随机相位 + IFFT 得到的信号是三角多项式，天然满足 x[i+n] == x[i]，
    因此直接截取一个周期就是无缝循环素材，不需要交叉淡化。
    """
    freqs = np.fft.rfftfreq(n, d=1.0 / SAMPLE_RATE)
    mag = np.asarray(shape_fn(freqs), dtype=np.float64)
    mag = np.maximum(mag, 0.0)
    mag[0] = 0.0  # 去掉 DC
    phase = rng.uniform(0.0, 2.0 * np.pi, size=freqs.size)
    spec = mag * np.exp(1j * phase)
    x = np.fft.irfft(spec, n=n)
    if normalize == "rms":
        return _normalize_rms(x)
    if normalize == "peak":
        return _normalize_peak(x)
    return x


def shaped_noise(n: int, rng: np.random.Generator, shape_fn) -> np.ndarray:
    """普通（非周期）塑形噪声，用于单次事件 / 脚步瞬态。"""
    freqs = np.fft.rfftfreq(n, d=1.0 / SAMPLE_RATE)
    mag = np.maximum(np.asarray(shape_fn(freqs), dtype=np.float64), 0.0)
    mag[0] = 0.0
    phase = rng.uniform(0.0, 2.0 * np.pi, size=freqs.size)
    return np.fft.irfft(mag * np.exp(1j * phase), n=n)


def periodic_lfo(n: int, rng: np.random.Generator, cycles: int) -> np.ndarray:
    """在整个循环缓冲内恰好完成 cycles 圈的正弦 LFO（保证 40 s 周期化）。"""
    t = np.arange(n, dtype=np.float64) / float(n)
    phase = rng.uniform(0.0, 2.0 * np.pi)
    return np.sin(2.0 * np.pi * float(cycles) * t + phase)


# ============================================================
# 2. WAV 读写（16-bit PCM，标准 RIFF/WAVE）
# ============================================================

def write_pcm16_wav(path: Path, samples: np.ndarray, dither_rng: np.random.Generator,
                    zero_edges: bool = False) -> None:
    """把 float 波形（1D mono 或 2D (n, channels)）量化为 16-bit PCM 写盘。

    量化前加 ±1 LSB 的 TPDF 抖动（dither），避免低电平尾音产生量化失真。
    """
    data = np.asarray(samples, dtype=np.float64)
    if data.ndim == 1:
        data = data[:, None]
    if data.ndim != 2:
        raise ValueError("samples 必须是 1D 或 2D 数组")
    # TPDF dither：两个均匀分布之和，范围 ±1 LSB，均值为 0
    dither = (dither_rng.random(data.shape) - 0.5) + (dither_rng.random(data.shape) - 0.5)
    q = np.round(data * INT16_SCALE + dither)
    q = np.clip(q, -32768.0, 32767.0).astype(np.int16)
    if zero_edges:
        # 单次音效：强制首尾样本为 0，彻底消除起播/结束咔哒（不影响循环底噪）
        q[0, :] = 0
        q[-1, :] = 0
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(data.shape[1])
        w.setsampwidth(2)
        w.setframerate(SAMPLE_RATE)
        w.writeframes(q.tobytes())


def read_pcm16_wav(path: Path):
    """读取 16-bit PCM WAV，返回 (int16 帧数组 (n, ch), sample_rate, sample_width, channels)。"""
    with wave.open(str(path), "rb") as w:
        channels = w.getnchannels()
        sample_width = w.getsampwidth()
        sample_rate = w.getframerate()
        frames_n = w.getnframes()
        raw = w.readframes(frames_n)
    if sample_width != 2:
        raise ValueError(f"{path.name}: 期望 16-bit PCM，实际 sample_width={sample_width}")
    data = np.frombuffer(raw, dtype="<i2")
    data = data[: frames_n * channels].reshape(frames_n, channels)
    return data, sample_rate, sample_width, channels


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


# ============================================================
# 3. 环境底噪 ambient_museum_loop.wav
# ============================================================

def _ambient_hvac_hum(n: int, rng: np.random.Generator) -> np.ndarray:
    """极低电平的 HVAC 风机嗡声：50 Hz 基频 + 谐波 + 整数圈风机调制。"""
    loop_seconds = n / SAMPLE_RATE
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE

    def snap(hz: float) -> float:
        # 把频率吸附到“整圈数”，保证在循环缓冲内严格周期（40 s 时 50 Hz -> 2000 圈）
        return round(hz * loop_seconds) / loop_seconds

    x = np.zeros(n, dtype=np.float64)
    for hz, amp in ((50.0, 0.55), (100.0, 0.28), (150.0, 0.13), (200.0, 0.07), (300.0, 0.03)):
        x += amp * np.sin(2.0 * np.pi * snap(hz) * t + rng.uniform(0.0, 2.0 * np.pi))
    # 风机叶片调制（同样是整圈正弦，避免周期性被破坏）
    for hz, depth in ((24.0, 0.10), (12.0, 0.06)):
        x *= 1.0 + depth * np.sin(2.0 * np.pi * snap(hz) * t + rng.uniform(0.0, 2.0 * np.pi))
    return _normalize_rms(x)


def _hall_ir(rng: np.random.Generator, duration_s: float = 1.35, rt60_s: float = 1.6,
             cutoff_hz: float = 1800.0) -> np.ndarray:
    """石质大厅混响冲激响应：指数衰减噪声 + 少量早期反射，能量归一。"""
    n = int(round(duration_s * SAMPLE_RATE))
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    ir = rng.standard_normal(n) * np.exp(-6.907755 * t / rt60_s)
    for delay_s, gain in ((0.011, 0.60), (0.019, 0.45), (0.031, 0.32),
                          (0.047, 0.20), (0.067, 0.14)):
        idx = int(round((delay_s + rng.uniform(0.0, 0.003)) * SAMPLE_RATE))
        if 0 <= idx < n:
            ir[idx] += gain * rng.uniform(0.4, 1.0) * 2.0
    ir = spectral_filter(ir, lambda f: lowpass_shape(f, cutoff_hz, 2) * highpass_shape(f, 60.0, 2))
    apply_fades(ir, 0, int(round(0.05 * SAMPLE_RATE)))
    energy = float(np.sqrt(np.sum(ir * ir)))  # 单位能量：卷积不改变输入总能量
    return ir / max(energy, 1e-15)


def _ambient_thud(rng: np.random.Generator, duration_s: float) -> np.ndarray:
    """远处低频建筑撞击声（门/楼板/通风阀），峰值归一。"""
    n = int(round(duration_s * SAMPLE_RATE))
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    center = rng.uniform(50.0, 80.0)
    body = shaped_noise(
        n, rng,
        lambda f: log_gauss(f, center, 0.65) * lowpass_shape(f, 190.0, 4) * highpass_shape(f, 26.0, 2),
    )
    body = _normalize_peak(body)
    env = attack_decay_env(t, rng.uniform(0.004, 0.008), rng.uniform(0.055, 0.085))
    x = 0.85 * body * env

    f0 = rng.uniform(44.0, 62.0)
    phase = 2.0 * np.pi * f0 * t + rng.uniform(0.0, 2.0 * np.pi)
    x += 0.80 * np.sin(phase) * attack_decay_env(t, 0.005, rng.uniform(0.060, 0.100))

    tick = shaped_noise(n, rng, lambda f: band_shape(f, 700.0, 2400.0, 3))
    tick = _normalize_peak(tick)
    x += 0.05 * tick * attack_decay_env(t, 0.0012, 0.006)

    x = spectral_filter(x, lambda f: lowpass_shape(f, 700.0, 4) * highpass_shape(f, 24.0, 2))
    apply_fades(x, int(round(0.004 * SAMPLE_RATE)), int(round(0.012 * SAMPLE_RATE)))
    return _normalize_peak(x)


def _ambient_creak(rng: np.random.Generator, duration_s: float, f0_hz: float) -> np.ndarray:
    """远处建筑木材/金属的低频吱声：低频谐波 + 慢速音高漂移 + 粘滑包络，峰值归一。"""
    n = int(round(duration_s * SAMPLE_RATE))
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE

    drift = shaped_noise(n, rng, lambda f: lowpass_shape(f, 2.5, 2) * highpass_shape(f, 0.15, 2))
    drift = _normalize_peak(drift)
    freq = f0_hz * (1.0 + 0.05 * drift)
    phase = 2.0 * np.pi * np.cumsum(freq) / SAMPLE_RATE

    wob = shaped_noise(n, rng, lambda f: lowpass_shape(f, 16.0, 2) * highpass_shape(f, 1.2, 2))
    wob = _normalize_peak(wob)
    env = attack_decay_env(t, duration_s * 0.15, duration_s * 0.50)
    env *= 0.55 + 0.45 * (0.5 + 0.5 * wob)

    x = 0.80 * np.sin(phase) * env
    x += 0.30 * np.sin(1.9 * phase + 0.6) * env
    x += 0.12 * np.sin(3.1 * phase + 1.4) * env

    friction = shaped_noise(n, rng, lambda f: band_shape(f, 150.0, 850.0, 2))
    friction = _normalize_peak(friction)
    x += 0.20 * friction * env

    x = spectral_filter(x, lambda f: lowpass_shape(f, 1400.0, 3))
    apply_fades(x, int(round(0.030 * SAMPLE_RATE)), int(round(0.050 * SAMPLE_RATE)))
    return _normalize_peak(x)


def _place_event(events: np.ndarray, event: np.ndarray, ir_l: np.ndarray, ir_r: np.ndarray,
                 start_sample: int, direct: float = 0.70, wet: float = 0.50) -> None:
    """把一次事件（含其石厅混响尾）按环绕方式混入立体声事件总线。"""
    direct_seg = event * direct
    add_wrapped(events[:, 0], direct_seg, start_sample)
    add_wrapped(events[:, 1], direct_seg, start_sample)

    tail_l = fft_convolve(event, ir_l) * wet
    tail_r = fft_convolve(event, ir_r) * wet
    add_wrapped(events[:, 0], tail_l, start_sample)
    add_wrapped(events[:, 1], tail_r, start_sample)


def _calibrate_mix(bed: np.ndarray, events: np.ndarray,
                   rms_target_dbfs: float, peak_target_dbfs: float) -> np.ndarray:
    """联立求解床噪声增益与事件增益：同时命中目标 RMS 和峰值。

    峰值由稀疏的远处建筑事件决定，RMS 由噪声床决定；先按事件峰值定位峰值电平，
    再解二次方程求床增益，迭代数次即可同时满足两项约束。
    """
    rms_target = _db_to_lin(rms_target_dbfs)
    peak_target = _db_to_lin(peak_target_dbfs)
    ms_bed = float(np.mean(bed * bed))
    g_e = 1.0
    for _ in range(64):
        ev = events * g_e
        ms_ev = float(np.mean(ev * ev))
        cross = float(np.mean(bed * ev))
        c = ms_ev - rms_target * rms_target
        disc = cross * cross - ms_bed * c
        if disc < 0.0:
            raise RuntimeError("校准失败：目标 RMS 过低（事件能量已超过目标）")
        g_b = (-cross + math.sqrt(disc)) / ms_bed
        cand = bed * g_b + ev
        peak = float(np.max(np.abs(cand)))
        if abs(peak - peak_target) <= peak_target * 1e-5:
            return cand
        if peak <= 0.0:
            raise RuntimeError("校准失败：混音峰值为 0")
        g_e *= peak_target / peak
    raise RuntimeError("校准失败：迭代未收敛")


def synth_ambient() -> np.ndarray:
    """合成 40 s / stereo 的馆内底噪（严格周期，可直接循环）。"""
    spec = AMBIENT_SPEC
    rng = np.random.default_rng(int(spec["seed"]))
    n = int(round(float(spec["seconds"]) * SAMPLE_RATE))
    f = np.fft.rfftfreq(n, d=1.0 / SAMPLE_RATE)

    # ---- 3.1 频谱形状：低频为主，中频空气感，高频极轻 ----
    def deep_shape(fr):
        return (log_gauss(fr, 30.0, 1.0) + 0.70 * log_gauss(fr, 58.0, 0.75)
                + 0.25 * log_gauss(fr, 105.0, 0.80)) * highpass_shape(fr, 14.0, 4)

    def lowmid_shape(fr):
        return (log_gauss(fr, 120.0, 0.85) + 0.50 * log_gauss(fr, 260.0, 0.90)) \
            * band_shape(fr, 30.0, 1200.0, 2)

    def air_shape(fr):
        return (log_gauss(fr, 220.0, 1.5) + 0.35 * log_gauss(fr, 700.0, 1.2)) \
            * band_shape(fr, 40.0, 3000.0, 2)

    def high_shape(fr):
        return log_gauss(fr, 4200.0, 1.4) * band_shape(fr, 1200.0, 12000.0, 2)

    # ---- 3.2 周期化噪声床 ----
    deep = periodic_noise(n, rng, deep_shape)
    lowmid_c = periodic_noise(n, rng, lowmid_shape)
    lowmid_l = periodic_noise(n, rng, lowmid_shape)
    lowmid_r = periodic_noise(n, rng, lowmid_shape)
    air_l = periodic_noise(n, rng, air_shape)
    air_r = periodic_noise(n, rng, air_shape)
    high_l = periodic_noise(n, rng, high_shape)
    high_r = periodic_noise(n, rng, high_shape)
    hum = _ambient_hvac_hum(n, rng)

    # ---- 3.3 慢速起伏（整圈 LFO，保证循环） ----
    breathing = 1.0 + 0.08 * periodic_lfo(n, rng, 2) + 0.05 * periodic_lfo(n, rng, 5)
    drift = (1.0 + 0.05 * periodic_lfo(n, rng, 1) + 0.03 * periodic_lfo(n, rng, 3)
             + 0.02 * periodic_lfo(n, rng, 7))
    deep = deep * breathing

    common = 0.450 * deep + 0.220 * lowmid_c + 0.020 * hum
    side_l = 0.120 * air_l + 0.055 * high_l + 0.070 * lowmid_l
    side_r = 0.120 * air_r + 0.055 * high_r + 0.070 * lowmid_r
    left = (common + side_l) * drift
    right = (common + side_r) * drift
    bed = np.stack([left, right], axis=1)

    # ---- 3.4 远处建筑事件（含环绕写入的混响尾） ----
    events = np.zeros((n, 2), dtype=np.float64)
    ir_l = _hall_ir(rng)
    ir_r = _hall_ir(rng)
    for ev_spec in AMBIENT_EVENTS:
        if ev_spec["kind"] == "thud":
            event = _ambient_thud(rng, float(ev_spec["duration_s"]))
        else:
            event = _ambient_creak(rng, float(ev_spec["duration_s"]), float(ev_spec["f0_hz"]))
        event = event * float(ev_spec["relative_peak"])
        _place_event(events, event, ir_l, ir_r,
                     int(round(float(ev_spec["at_s"]) * SAMPLE_RATE)))

    # ---- 3.5 联立校准到目标 RMS / 峰值 ----
    events = _normalize_peak(events)
    total = _calibrate_mix(bed, events,
                           float(spec["rms_target_dbfs"]),
                           float(spec["peak_target_dbfs"]))
    return total


# ============================================================
# 4. 石质地面脚步 footstep_stone_01..06.wav
# ============================================================

@dataclass(frozen=True)
class FootstepSpec:
    index: int
    seed: int
    duration_s: float
    peak_dbfs: float
    heel_hz: float
    body_hz: float
    tick_brightness: float   # 0..1，接触瞬间高频“叩”声的明亮度
    scuff_amount: float      # 0..1，鞋底摩擦量
    scuff_tau_s: float
    double_contact: bool
    toe_delay_s: float
    toe_level: float
    character: str


FOOTSTEP_SPECS = (
    FootstepSpec(1, 20260715, 0.28, -4.0, 128.0, 210.0, 0.65, 0.35, 0.070, False, 0.0, 0.0,
                 "轻跟落地 + 短摩擦，中等明亮"),
    FootstepSpec(2, 20260716, 0.24, -5.5, 150.0, 262.0, 0.85, 0.18, 0.045, False, 0.0, 0.0,
                 "前掌轻触，干燥明亮，摩擦短"),
    FootstepSpec(3, 20260717, 0.32, -3.2, 120.0, 185.0, 0.55, 0.45, 0.085, True, 0.078, 0.38,
                 "脚跟 + 前掌双接触，中等摩擦"),
    FootstepSpec(4, 20260718, 0.26, -6.4, 96.0, 152.0, 0.25, 0.50, 0.095, False, 0.0, 0.0,
                 "沉闷、厚底、低频重"),
    FootstepSpec(5, 20260719, 0.23, -4.8, 140.0, 238.0, 0.95, 0.25, 0.055, False, 0.0, 0.0,
                 "急促轻快，高频颗粒感强"),
    FootstepSpec(6, 20260720, 0.34, -7.1, 108.0, 174.0, 0.40, 0.70, 0.110, False, 0.0, 0.0,
                 "轻扫摩擦为主，最柔和"),
)


def _short_room_ir(rng: np.random.Generator, duration_s: float = 0.16,
                   rt60_s: float = 0.20, cutoff_hz: float = 3800.0) -> np.ndarray:
    """脚步用的短混响（石厅近场反射），能量归一。"""
    n = int(round(duration_s * SAMPLE_RATE))
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    ir = rng.standard_normal(n) * np.exp(-6.907755 * t / rt60_s)
    for delay_s, gain in ((0.0045, 0.55), (0.0085, 0.40), (0.0140, 0.25)):
        idx = int(round(delay_s * SAMPLE_RATE))
        if 0 <= idx < n:
            ir[idx] += gain * rng.uniform(0.5, 1.0)
    ir = spectral_filter(ir, lambda f: lowpass_shape(f, cutoff_hz, 2) * highpass_shape(f, 120.0, 2))
    apply_fades(ir, 0, int(round(0.02 * SAMPLE_RATE)))
    ir /= max(float(np.sqrt(np.sum(ir * ir))), 1e-15)
    return ir


def _footstep_contact(rng: np.random.Generator, total_n: int, spec: FootstepSpec,
                      delay_s: float, level: float, pitch: float,
                      bright: float, scuff_scale: float) -> np.ndarray:
    """合成一次“鞋底触石 + 摩擦”的瞬态，放在 delay_s 处；返回总长 total_n 的段。"""
    out = np.zeros(total_n, dtype=np.float64)
    start = int(round(delay_s * SAMPLE_RATE))
    m = total_n - start
    if m < int(0.05 * SAMPLE_RATE):
        return out
    t = np.arange(m, dtype=np.float64) / SAMPLE_RATE

    # (a) 接触瞬间高频“叩”：短噪声脉冲
    tick_center = 1600.0 + 4200.0 * (spec.tick_brightness * bright)
    tick = shaped_noise(m, rng, lambda f: band_shape(f, 500.0, tick_center + 2600.0, 2))
    tick = _normalize_peak(tick)
    tick_env = attack_decay_env(t, 0.0008, 0.0045)

    # (b) 鞋跟/鞋底低频冲击：带轻微下滑音高
    f0 = spec.heel_hz * pitch
    f_inst = f0 * (1.0 + 0.18 * np.exp(-t / 0.012))
    phase = 2.0 * np.pi * np.cumsum(f_inst) / SAMPLE_RATE
    thump_env = attack_decay_env(t, 0.0022, 0.026)
    thump = np.sin(phase) * thump_env + 0.42 * np.sin(1.94 * phase + 0.5) * thump_env

    # (c) 石材板体共振：三个衰减模态
    body = np.zeros(m, dtype=np.float64)
    for mult, amp, tau in ((1.0, 1.0, 0.11), (2.35, 0.50, 0.070), (3.90, 0.25, 0.045)):
        body += (amp * np.sin(2.0 * np.pi * spec.body_hz * pitch * mult * t
                              + rng.uniform(0.0, 2.0 * np.pi))
                 * attack_decay_env(t, 0.0018, tau))

    # (d) 鞋底摩擦：带通噪声，稍晚起音、颗粒起伏
    friction = shaped_noise(m, rng, lambda f: band_shape(f, 850.0, 3800.0, 2))
    friction = _normalize_peak(friction)
    fric_delay = rng.uniform(0.006, 0.016)
    fric_env = attack_decay_env(t - fric_delay, 0.012, spec.scuff_tau_s)
    grain = shaped_noise(m, rng, lambda f: lowpass_shape(f, 60.0, 2) * highpass_shape(f, 4.0, 2))
    grain = _normalize_peak(grain)
    grain = 0.72 + 0.28 * (0.5 + 0.5 * grain)

    x = (0.55 * tick * tick_env
         + 0.62 * thump
         + 0.30 * body
         + 0.55 * spec.scuff_amount * scuff_scale * friction * fric_env * grain)

    # (e) 短促石厅反射
    ir = _short_room_ir(rng)
    tail = fft_convolve(x, ir)
    x = x + 0.16 * tail[:m]

    out[start:start + m] = x * level
    return out


def synth_footstep(spec: FootstepSpec) -> np.ndarray:
    """合成单条石质地面脚步（mono，结尾快速衰减到 0）。"""
    rng = np.random.default_rng(int(spec.seed))
    n = int(round(float(spec.duration_s) * SAMPLE_RATE))

    y = _footstep_contact(rng, n, spec, delay_s=0.0, level=1.0,
                          pitch=1.0, bright=1.0, scuff_scale=1.0)
    if spec.double_contact:
        y += _footstep_contact(rng, n, spec, delay_s=spec.toe_delay_s, level=spec.toe_level,
                               pitch=1.19, bright=0.72, scuff_scale=0.55)

    fade_in = int(round(0.0015 * SAMPLE_RATE))
    fade_out = int(round(max(0.030, 0.16 * n / SAMPLE_RATE) * SAMPLE_RATE))
    apply_fades(y, fade_in, fade_out)
    y = _normalize_peak(y, _db_to_lin(float(spec.peak_dbfs)))
    return y


# ============================================================
# 5. 磁盘复测 / 验收
# ============================================================

def _pairwise_correlation(frames_list) -> dict:
    """六条脚步两两零延迟归一化互相关（数值证明“六条有差异”）。"""
    pairs = []
    max_abs = 0.0
    for i in range(len(frames_list)):
        for j in range(i + 1, len(frames_list)):
            a = frames_list[i][:, 0].astype(np.float64) / FULL_SCALE
            b = frames_list[j][:, 0].astype(np.float64) / FULL_SCALE
            m = min(a.size, b.size)
            aa = a[:m]
            bb = b[:m]
            denom = math.sqrt(float(np.dot(aa, aa)) * float(np.dot(bb, bb)))
            corr = float(np.dot(aa, bb) / denom) if denom > 0 else 0.0
            pairs.append({"pair": [i + 1, j + 1], "correlation": round(corr, 4)})
            max_abs = max(max_abs, abs(corr))
    return {"max_abs_correlation": round(max_abs, 4), "pairs": pairs}


def _ambient_extra(frames: np.ndarray) -> dict:
    """环境底噪专项复测：循环接缝连续性、立体声相关、频段能量。"""
    x = frames.astype(np.float64) / FULL_SCALE
    n, ch = x.shape
    sr = SAMPLE_RATE

    # --- 接缝：首样本 vs 末样本，以及相邻样本差分布 ---
    seam = np.abs(x[0, :] - x[-1, :])
    deltas = np.abs(np.diff(x, axis=0)).ravel()
    p999 = float(np.percentile(deltas, 99.9))
    median_delta = float(np.median(deltas))
    max_delta = float(deltas.max())
    seam_lsb = float(np.max(seam) * FULL_SCALE)
    seam_delta_db = _lin_to_db(float(np.max(seam)))

    # --- 接缝两侧 10 ms 窗 RMS 与全曲典型 10 ms 窗 RMS 对比 ---
    win = int(round(0.010 * sr))
    seam_win = np.concatenate([x[-win:, :], x[:win, :]], axis=0)
    seam_win_rms = _rms(seam_win)
    k = n // win
    block = x[: k * win, :].reshape(k, win, ch)
    block_rms = np.sqrt(np.mean(block * block, axis=1))  # (k, ch)
    median_win_rms = float(np.median(block_rms))
    seam_win_db = _lin_to_db(seam_win_rms)
    median_win_db = _lin_to_db(median_win_rms)

    # --- 立体声相关 / 通道平衡 ---
    lr_corr = float(np.corrcoef(x[:, 0], x[:, 1])[0, 1])
    rms_ch = [float(np.sqrt(np.mean(x[:, c] ** 2))) for c in range(ch)]
    rms_ch_db = [_lin_to_db(v) for v in rms_ch]
    imbalance = abs(rms_ch_db[0] - rms_ch_db[1])

    # --- 频段 RMS（证明低频 HVAC 为主、高频极轻） ---
    mono = x.mean(axis=1)
    power = np.abs(np.fft.rfft(mono)) ** 2
    freqs = np.fft.rfftfreq(n, d=1.0 / sr)
    band_rms_db = {}
    for lo, hi in ((20, 60), (60, 250), (250, 1000), (1000, 4000), (4000, 12000)):
        sel = (freqs >= lo) & (freqs < hi)
        ms_band = 2.0 * float(np.sum(power[sel])) / (n * n)
        band_rms_db[f"{lo}-{hi}"] = round(10.0 * math.log10(max(ms_band, 1e-30)), 2)

    return {
        "loop": {
            "construction": "frequency-domain periodic synthesis + circular event placement; "
                            "no crossfade/wrap seam processing",
            "first_last_delta_lsb": round(seam_lsb, 2),
            "first_last_delta_dbfs": round(seam_delta_db, 2),
            "median_adjacent_delta_lsb": round(median_delta * FULL_SCALE, 2),
            "p999_adjacent_delta_lsb": round(p999 * FULL_SCALE, 2),
            "max_adjacent_delta_lsb": round(max_delta * FULL_SCALE, 2),
            "seam_delta_below_p999": bool(seam_lsb <= max(4.0, p999 * FULL_SCALE)),
        },
        "seam_window": {
            "seam_20ms_rms_dbfs": round(seam_win_db, 3),
            "median_10ms_window_rms_dbfs": round(median_win_db, 3),
            "difference_db": round(seam_win_db - median_win_db, 3),
        },
        "stereo": {
            "lr_correlation": round(lr_corr, 4),
            "channel_rms_dbfs": [round(v, 3) for v in rms_ch_db],
            "channel_rms_imbalance_db": round(imbalance, 3),
        },
        "band_rms_dbfs": band_rms_db,
    }


def _footstep_extra(frames: np.ndarray) -> dict:
    """单条脚步专项复测：结尾衰减、首尾样本、频谱重心。"""
    ints = frames[:, 0].astype(np.int64)
    x = ints.astype(np.float64) / FULL_SCALE
    n = x.size
    sr = SAMPLE_RATE

    last5 = int(round(0.005 * sr))
    tail5_rms = _rms(x[-last5:])

    win = int(round(0.010 * sr))
    k = n // win
    block = x[: k * win].reshape(k, win)
    block_rms = np.sqrt(np.mean(block * block, axis=1))
    last_blocks = [round(_lin_to_db(v), 2) for v in block_rms[-6:]]
    # 结尾是否快速单调衰减（允许 5% 的颗粒起伏）
    decaying = True
    for i in range(1, len(block_rms[-6:])):
        if block_rms[-6:][i] > block_rms[-6:][i - 1] * 1.05:
            decaying = False
            break

    # 频谱重心
    spec = np.abs(np.fft.rfft(x))
    freqs = np.fft.rfftfreq(n, d=1.0 / sr)
    centroid = float(np.sum(freqs * spec) / max(np.sum(spec), 1e-15))

    return {
        "tail": {
            "last_5ms_rms_dbfs": round(_lin_to_db(tail5_rms), 2),
            "last_10ms_block_rms_dbfs": last_blocks,
            "decaying_to_end": bool(decaying),
        },
        "edge_samples": {
            "first_sample_int16": int(ints[0]),
            "last_sample_int16": int(ints[-1]),
        },
        "spectral_centroid_hz": round(centroid, 1),
    }


def measure_wav(path: Path, role: str):
    """从磁盘读取并复测一个 WAV；role = 'ambient' | 'footstep'。"""
    ints, sr, sample_width, channels = read_pcm16_wav(path)
    x = ints.astype(np.float64) / FULL_SCALE
    frames_n = int(ints.shape[0])
    peak_int = int(np.max(np.abs(ints.astype(np.int32))))
    peak_db = _lin_to_db(float(peak_int) / FULL_SCALE)
    rms_db = _lin_to_db(_rms(x))
    rms_ch = [_lin_to_db(_rms(x[:, c])) for c in range(channels)]

    m = {
        "file": path.name,
        "bytes": int(path.stat().st_size),
        "sha256": sha256_file(path),
        "sample_rate_hz": int(sr),
        "bit_depth": sample_width * 8,
        "channels": int(channels),
        "frames": frames_n,
        "duration_s": round(frames_n / float(sr), 6),
        "peak_dbfs": round(peak_db, 3),
        "rms_dbfs": round(rms_db, 3),
        "per_channel_rms_dbfs": [round(v, 3) for v in rms_ch],
        "max_abs_int16": peak_int,
        "clipped_sample_count": int(np.count_nonzero(np.abs(ints.astype(np.int32)) >= 32767)),
        "dc_offset_dbfs": round(_lin_to_db(abs(float(np.mean(x)))), 2),
    }
    if role == "ambient":
        m.update(_ambient_extra(ints))
    elif role == "footstep":
        m.update(_footstep_extra(ints))
    return m, ints


def measure_all(out_dir: Path) -> dict:
    """复测目录下全部音频；缺失文件以 missing=True 记录（不抛异常，交给验收报告）。"""
    result = {"ambient": None, "footsteps": [], "missing": []}
    ambient_path = out_dir / AMBIENT_FILENAME
    if ambient_path.exists():
        result["ambient"] = measure_wav(ambient_path, "ambient")[0]
    else:
        result["missing"].append(AMBIENT_FILENAME)

    foot_frames = []
    for fname in FOOTSTEP_FILENAMES:
        p = out_dir / fname
        if p.exists():
            m, ints = measure_wav(p, "footstep")
            result["footsteps"].append(m)
            foot_frames.append(ints)
        else:
            result["missing"].append(fname)
            result["footsteps"].append({"file": fname, "missing": True})

    if len(foot_frames) >= 2:
        result["footstep_distinctness"] = _pairwise_correlation(foot_frames)
    else:
        result["footstep_distinctness"] = None
    result["footstep_frames"] = foot_frames
    return result


def _check(checks: list, name: str, ok: bool, detail: str) -> bool:
    checks.append({"name": name, "ok": bool(ok), "detail": detail})
    return bool(ok)


def _fmt_check_table(checks: list) -> str:
    lines = []
    for c in checks:
        mark = "PASS" if c["ok"] else "FAIL"
        lines.append(f"  [{mark}] {c['name']}: {c['detail']}")
    return "\n".join(lines)


def verify_assets(out_dir: Path, manifest: dict | None = None,
                  compare_manifest: bool = False,
                  measurements: dict | None = None,
                  require_docs: bool = True) -> dict:
    """完整验收：格式/时长/电平/无削波/循环接缝/结尾衰减/可复现/文档齐全。"""
    if measurements is None:
        measurements = measure_all(out_dir)
    checks: list = []
    amb = measurements["ambient"]
    foots = measurements["footsteps"]

    # ---------- 文件存在性 ----------
    _check(checks, "ambient 文件存在", amb is not None,
           AMBIENT_FILENAME if amb is not None else "缺失")
    missing = measurements.get("missing", [])
    _check(checks, "全部 7 个 WAV 存在", not missing,
           "全部存在" if not missing else f"缺失: {', '.join(missing)}")
    _check(checks, "脚步数量 = 6", len([m for m in foots if not m.get("missing")]) == 6,
           f"{len([m for m in foots if not m.get('missing')])} 条")

    # ---------- ambient 验收 ----------
    if amb is not None:
        loop = amb["loop"]
        seam_win = amb["seam_window"]
        stereo = amb["stereo"]

        _check(checks, "ambient 采样率 48000 Hz", amb["sample_rate_hz"] == SAMPLE_RATE,
               f"{amb['sample_rate_hz']} Hz")
        _check(checks, "ambient 16-bit PCM", amb["bit_depth"] == BIT_DEPTH, f"{amb['bit_depth']} bit")
        _check(checks, "ambient 立体声", amb["channels"] == 2, f"{amb['channels']} ch")
        _check(checks, "ambient 时长 30-45 s", 30.0 <= amb["duration_s"] <= 45.0,
               f"{amb['duration_s']:.3f} s")
        _check(checks, "ambient RMS -28 ~ -24 dBFS", -28.0 <= amb["rms_dbfs"] <= -24.0,
               f"{amb['rms_dbfs']:.3f} dBFS")
        _check(checks, "ambient 峰值 <= -6 dBFS", amb["peak_dbfs"] <= -6.0,
               f"{amb['peak_dbfs']:.3f} dBFS")
        _check(checks, "ambient 无削波", amb["clipped_sample_count"] == 0,
               f"削波样本 {amb['clipped_sample_count']}，max|int16|={amb['max_abs_int16']}")
        _check(checks, "ambient 循环首尾样本连续",
               loop["seam_delta_below_p999"],
               f"首尾差 {loop['first_last_delta_lsb']:.2f} LSB "
               f"({loop['first_last_delta_dbfs']:.1f} dBFS)，"
               f"相邻差 99.9% 分位 {loop['p999_adjacent_delta_lsb']:.2f} LSB")
        _check(checks, "ambient 接缝窗能量无跳变",
               abs(seam_win["difference_db"]) <= 1.5,
               f"接缝 20 ms 窗 RMS {seam_win['seam_20ms_rms_dbfs']:.2f} dBFS vs "
               f"典型 10 ms 窗中位 {seam_win['median_10ms_window_rms_dbfs']:.2f} dBFS，"
               f"差 {seam_win['difference_db']:+.2f} dB")
        _check(checks, "ambient 左右声道平衡",
               stereo["channel_rms_imbalance_db"] <= 1.0,
               f"失衡 {stereo['channel_rms_imbalance_db']:.2f} dB，"
               f"L/R 相关 {stereo['lr_correlation']:.3f}")
        _check(checks, "ambient 立体声（非双单声道）",
               0.20 <= stereo["lr_correlation"] <= 0.995,
               f"L/R 相关系数 {stereo['lr_correlation']:.3f}")
        bands = amb["band_rms_dbfs"]
        _check(checks, "ambient 低频能量为主（20-60 Hz > 250-1000 Hz）",
               bands["20-60"] > bands["250-1000"],
               f"20-60 Hz {bands['20-60']:.1f} dBFS vs 250-1000 Hz {bands['250-1000']:.1f} dBFS")
        _check(checks, "ambient DC 偏置可忽略", amb["dc_offset_dbfs"] <= -70.0,
               f"{amb['dc_offset_dbfs']:.1f} dBFS")

    # ---------- footstep 验收 ----------
    for m in foots:
        if m.get("missing"):
            continue
        name = m["file"]
        tail = m["tail"]
        _check(checks, f"{name} 采样率 48000 Hz", m["sample_rate_hz"] == SAMPLE_RATE,
               f"{m['sample_rate_hz']} Hz")
        _check(checks, f"{name} 16-bit PCM", m["bit_depth"] == BIT_DEPTH, f"{m['bit_depth']} bit")
        _check(checks, f"{name} 单声道", m["channels"] == 1, f"{m['channels']} ch")
        _check(checks, f"{name} 时长 0.22-0.35 s", 0.22 <= m["duration_s"] <= 0.35,
               f"{m['duration_s']:.3f} s")
        _check(checks, f"{name} 峰值 -8 ~ -3 dBFS", -8.0 <= m["peak_dbfs"] <= -3.0,
               f"{m['peak_dbfs']:.3f} dBFS")
        _check(checks, f"{name} 无削波", m["clipped_sample_count"] == 0,
               f"削波样本 {m['clipped_sample_count']}，max|int16|={m['max_abs_int16']}")
        _check(checks, f"{name} 结尾快速衰减", tail["last_5ms_rms_dbfs"] <= -55.0 and (tail["decaying_to_end"] or tail["last_5ms_rms_dbfs"] <= -75.0),
               f"最后 5 ms RMS {tail['last_5ms_rms_dbfs']:.1f} dBFS，"
               f"末段 {'单调' if tail['decaying_to_end'] else '非单调'}衰减")
        _check(checks, f"{name} 首尾样本为 0",
               m["edge_samples"]["first_sample_int16"] == 0 and m["edge_samples"]["last_sample_int16"] == 0,
               f"first={m['edge_samples']['first_sample_int16']}, "
               f"last={m['edge_samples']['last_sample_int16']}")

    # ---------- 六条差异 ----------
    distinct = measurements.get("footstep_distinctness")
    if distinct:
        _check(checks, "六条脚步互不雷同（max |corr| <= 0.60）",
               distinct["max_abs_correlation"] <= 0.60,
               f"最大两两相关 {distinct['max_abs_correlation']:.3f}")
        centroids = [m["spectral_centroid_hz"] for m in foots if not m.get("missing")]
        _check(checks, "六条脚步频谱重心有差异",
               (max(centroids) - min(centroids)) >= 50.0,
               f"{min(centroids):.0f} Hz ~ {max(centroids):.0f} Hz")

    # ---------- 与 MANIFEST 对比（--verify-only） ----------
    if compare_manifest:
        _check(checks, "MANIFEST 可解析", manifest is not None,
               "MANIFEST.json 已加载" if manifest else "MANIFEST.json 缺失或损坏")
        if manifest:
            by_name = {}
            if amb is not None:
                by_name[AMBIENT_FILENAME] = amb
            for m in foots:
                if not m.get("missing"):
                    by_name[m["file"]] = m
            for asset in manifest.get("assets", []):
                fname = asset.get("file", "?")
                cur = by_name.get(fname)
                if cur is None:
                    _check(checks, f"{fname} 存在（MANIFEST 记录）", False, "文件缺失")
                    continue
                _check(checks, f"{fname} sha256 与 MANIFEST 一致",
                       cur["sha256"] == asset.get("sha256"),
                       cur["sha256"][:16] + "...")
                _check(checks, f"{fname} 字节数与 MANIFEST 一致",
                       cur["bytes"] == asset.get("bytes"),
                       f"{cur['bytes']} bytes")
                gen = asset.get("generation", {})
                if "seed" in gen:
                    _check(checks, f"{fname} 记录 seed", True, f"seed={gen['seed']}")

    # ---------- 文档齐全 ----------
    if require_docs:
        for doc in (LICENSE_FILENAME, README_FILENAME):
            p = out_dir / doc
            _check(checks, f"文档 {doc} 存在", p.exists() and p.stat().st_size > 0,
                   f"{p.stat().st_size} bytes" if p.exists() else "缺失")
    ok = all(c["ok"] for c in checks)
    return {"ok": ok, "checks": checks, "measurements": measurements}


# ============================================================
# 6. MANIFEST / README / LICENSE 生成
# ============================================================

def build_manifest(measurements: dict) -> dict:
    """用磁盘实测结果构建机器可读清单（生成参数 + 实测指标 + sha256）。"""
    amb = measurements["ambient"]
    foots = [m for m in measurements["footsteps"] if not m.get("missing")]
    distinct = measurements.get("footstep_distinctness")

    ambient_asset = {
        "file": AMBIENT_FILENAME,
        "kind": "ambient_loop",
        "usage": "Gate3 博物馆纪实展厅常驻室内底噪（无缝循环播放；无音乐/人声/外部街道声）",
        "channels": amb["channels"],
        "sample_rate_hz": amb["sample_rate_hz"],
        "bit_depth": amb["bit_depth"],
        "frames": amb["frames"],
        "duration_s": amb["duration_s"],
        "bytes": amb["bytes"],
        "sha256": amb["sha256"],
        "generation": {
            "seed": AMBIENT_SPEC["seed"],
            "target_duration_s": AMBIENT_SPEC["seconds"],
            "rms_target_dbfs": AMBIENT_SPEC["rms_target_dbfs"],
            "peak_target_dbfs": AMBIENT_SPEC["peak_target_dbfs"],
            "loop_seconds": AMBIENT_SPEC["seconds"],
            "loop_construction": "frequency-domain periodic synthesis (random-phase IFFT, "
                                 "integer-cycle LFO/hum) + circular event placement + hall IR tails; "
                                 "no crossfade",
            "events": [dict(e) for e in AMBIENT_EVENTS],
        },
        "measured": {
            "peak_dbfs": amb["peak_dbfs"],
            "rms_dbfs": amb["rms_dbfs"],
            "per_channel_rms_dbfs": amb["per_channel_rms_dbfs"],
            "dc_offset_dbfs": amb["dc_offset_dbfs"],
            "max_abs_int16": amb["max_abs_int16"],
            "clipped_sample_count": amb["clipped_sample_count"],
        },
        "loop_verification": amb["loop"],
        "seam_window": amb["seam_window"],
        "stereo": amb["stereo"],
        "band_rms_dbfs": amb["band_rms_dbfs"],
    }

    foot_assets = []
    for spec, m in zip(FOOTSTEP_SPECS, foots):
        foot_assets.append({
            "file": m["file"],
            "kind": "footstep_stone",
            "usage": f"石质地面脚步 {spec.index}/6：{spec.character}",
            "channels": m["channels"],
            "sample_rate_hz": m["sample_rate_hz"],
            "bit_depth": m["bit_depth"],
            "frames": m["frames"],
            "duration_s": m["duration_s"],
            "bytes": m["bytes"],
            "sha256": m["sha256"],
            "generation": {
                "seed": spec.seed,
                "target_duration_s": spec.duration_s,
                "peak_target_dbfs": spec.peak_dbfs,
                "heel_hz": spec.heel_hz,
                "body_hz": spec.body_hz,
                "tick_brightness": spec.tick_brightness,
                "scuff_amount": spec.scuff_amount,
                "scuff_tau_s": spec.scuff_tau_s,
                "double_contact": spec.double_contact,
                "toe_delay_s": spec.toe_delay_s,
                "toe_level": spec.toe_level,
                "character": spec.character,
            },
            "measured": {
                "peak_dbfs": m["peak_dbfs"],
                "rms_dbfs": m["rms_dbfs"],
                "dc_offset_dbfs": m["dc_offset_dbfs"],
                "max_abs_int16": m["max_abs_int16"],
                "clipped_sample_count": m["clipped_sample_count"],
            },
            "tail": m["tail"],
            "edge_samples": m["edge_samples"],
            "spectral_centroid_hz": m["spectral_centroid_hz"],
        })

    return {
        "schema": MANIFEST_SCHEMA,
        "generator": {
            "script": "scripts/generate_gate3_audio.py",
            "version": GENERATOR_VERSION,
            "python": platform.python_version(),
            "numpy": np.__version__,
            "deterministic": True,
            "note": "同一 numpy 版本 + 固定 seed 重复运行生成字节级一致的 WAV；sha256 为实证。",
        },
        "project": "D:/szcz — Godot Gate3「博物馆纪实」",
        "license": {
            "id": "CC0-1.0",
            "file": LICENSE_FILENAME,
            "url": "https://creativecommons.org/publicdomain/zero/1.0/",
            "third_party_samples": False,
            "recordings": False,
            "music_or_voice": False,
        },
        "format": {
            "container": "RIFF/WAVE",
            "encoding": "PCM 16-bit little-endian",
            "sample_rate_hz": SAMPLE_RATE,
            "bit_depth": BIT_DEPTH,
        },
        "master_seed": MASTER_SEED,
        "assets": [ambient_asset] + foot_assets,
        "footstep_distinctness": distinct,
        "verification": {
            "method": "从磁盘重新读取 WAV 后计算：时长/采样率/通道/峰值/RMS/削波/循环首尾差/"
                      "接缝窗能量/结尾衰减/两两相关；命令见 README",
            "listening_test": "未进行人耳主观听感验收（仅数值指标）",
        },
    }


def render_readme(manifest: dict) -> str:
    """由实测数据生成中文 README（数字全部来自磁盘复测，避免文档与资产不一致）。"""
    amb = manifest["assets"][0]
    foots = manifest["assets"][1:]
    loop = amb["loop_verification"]
    seam = amb["seam_window"]
    stereo = amb["stereo"]
    bands = amb["band_rms_dbfs"]
    distinct = manifest.get("footstep_distinctness") or {}
    m_amb = amb["measured"]

    amb_row = (f"| `{amb['file']}` | 馆内常驻底噪，无缝循环 | {amb['channels']} (stereo) | "
               f"{amb['duration_s']:.3f} s | {m_amb['peak_dbfs']:.2f} | {m_amb['rms_dbfs']:.2f} | "
               f"{amb['generation']['seed']} |")
    foot_rows = []
    for asset in foots:
        g = asset["generation"]
        me = asset["measured"]
        foot_rows.append(
            f"| `{asset['file']}` | 石质地面脚步 {g['character']} | {asset['channels']} (mono) | "
            f"{asset['duration_s']:.3f} s | {me['peak_dbfs']:.2f} | {me['rms_dbfs']:.2f} | {g['seed']} |"
        )

    pairs = distinct.get("pairs", [])
    centroids = []
    for asset in foots:
        centroids.append(f"`{asset['file']}` {asset['spectral_centroid_hz']:.0f} Hz")
    corr_pairs = "、".join(f"{p['pair'][0]}-{p['pair'][1]} {p['correlation']:+.2f}" for p in pairs[:6])
    all_corrs = " ".join(f"{p['correlation']:+.2f}" for p in pairs)

    total_bytes = sum(a["bytes"] for a in manifest["assets"])

    return f"""# Gate3「博物馆纪实」音频资产（CC0-1.0）

> 本目录全部音频由本项目脚本 [`scripts/generate_gate3_audio.py`](../../../scripts/generate_gate3_audio.py)
> 用 numpy + Python 标准库 `wave` **程序化合成**，不含任何第三方采样、录音、采样库、音乐或人声，
> 生成过程不联网。生成参数（seed / 采样率 / 时长 / 目标电平）与实测指标见 `MANIFEST.json`；
> 权利声明见 `LICENSE_CC0.txt`（CC0-1.0 公共领域贡献，可商用）。

## 1. 文件清单与实测指标

| 文件 | 用途 | 通道 | 时长 | 峰值 (dBFS) | RMS (dBFS) | seed |
|---|---|---|---|---|---|---|
{amb_row}
{chr(10).join(foot_rows)}

- 总大小：{total_bytes} 字节；全部为 48 kHz / 16-bit PCM RIFF/WAVE。
- 生成时间与校验：以本文件系统时间戳为准；每个文件 sha256 见 `MANIFEST.json`。

## 2. 用途

- **`ambient_museum_loop.wav`**：展厅常驻室内底噪（loop）。安静、温暖、真实的室内 room tone：
  低频 HVAC/空气流动（50 Hz 基频及谐波、极低电平）、极轻的宽带空气噪声、偶发远处低频建筑声
  （0.22 s 撞击 @ 11.7 s，带石厅混响尾）与两条远处建筑吱声。**不含**音乐、人声、明显可识别的
  室外街道声；音量低，不抢展签阅读与交互反馈。
- **`footstep_stone_01.wav` … `footstep_stone_06.wav`**：石质地面鞋底轻触 + 摩擦的 6 条差异样本
  （时长 0.23–0.34 s）。六条在音高/明亮度/摩擦量/时长/峰值上均不同，实测两两最大归一化相关仅
  {distinct.get('max_abs_correlation', 0.0):.2f}，可随机轮播避免重复感。单声道便于
  `AudioStreamPlayer3D` 做位置衰减与声像（立体声脚步会破坏 3D 定位）。

## 3. 循环方式（ambient）

- **构造方式：频域周期化合成，无交叉淡化。** 所有噪声床在 40 s 循环周期内以随机相位直接 IFFT
  （天然周期），低频正弦与慢速 LFO 均取整圈数；远处建筑事件及其混响尾按环绕（wrap）方式写入，
  等价于把事件按循环长度做周期延拓。因此整段在**样本级严格周期**，接缝不是“拼”出来的。
- **实测接缝数据：**
  - 首尾样本差 = **{loop['first_last_delta_lsb']:.2f} LSB**（{loop['first_last_delta_dbfs']:.1f} dBFS）；
  - 相邻样本差中位数 {loop['median_adjacent_delta_lsb']:.2f} LSB、99.9% 分位
    {loop['p999_adjacent_delta_lsb']:.2f} LSB、最大值 {loop['max_adjacent_delta_lsb']:.2f} LSB
    （首尾差远小于正常相邻样本跳变，接缝不可闻）；
  - 跨接缝 20 ms 窗 RMS = {seam['seam_20ms_rms_dbfs']:.2f} dBFS，全曲 10 ms 窗 RMS 中位数
    {seam['median_10ms_window_rms_dbfs']:.2f} dBFS，差 **{seam['difference_db']:+.2f} dB**（无能量跳变）。
- **引擎侧建议：** Godot 4 导入该 WAV 时设置 Loop Mode = **Forward**（循环点采样级精确，
  不需要 engine 端交叉淡化）；本资产未修改任何 Godot 代码/场景，接入由 Godot 任务负责。

## 4. 格式与响度

- 采样率 **48000 Hz**，位深 **16-bit**，容器 RIFF/WAVE，PCM。
- ambient：**stereo**，40.000 s，**RMS {m_amb['rms_dbfs']:.2f} dBFS**（目标 -28 ~ -24），
  **峰值 {m_amb['peak_dbfs']:.2f} dBFS**（≤ -6 dBFS 上限，保留 ≥ 6 dB 余量）。
  左右声道 RMS 失衡 {stereo['channel_rms_imbalance_db']:.2f} dB，L/R 相关 {stereo['lr_correlation']:.3f}
  （低频同相、空气感声部去相关）。
  频段能量：20–60 Hz {bands['20-60']:.1f} dBFS、60–250 Hz {bands['60-250']:.1f} dBFS、
  250–1000 Hz {bands['250-1000']:.1f} dBFS、1–4 kHz {bands['1000-4000']:.1f} dBFS、
  4–12 kHz {bands['4000-12000']:.1f} dBFS（低频为主、高频极轻）。
- footsteps：**mono**，0.23–0.34 s，峰值 -7.1 ~ -3.2 dBFS（各文件见上表），无削波；
  首尾样本强制为 0，结尾快速衰减（最后 5 ms RMS 均 ≤ -55 dBFS，详见 MANIFEST）。
  频谱重心范围 {min(a['spectral_centroid_hz'] for a in foots):.0f}–{max(a['spectral_centroid_hz'] for a in foots):.0f} Hz。
- 建议混音（仅供参考，最终以场景试听为准）：ambient 总线约 -18 ~ -22 dB，单次脚步约 -8 ~ -12 dB，
  相对 0 dBFS 主总线；环境音需明显低于展签/交互反馈音。

## 5. 生成 / 复现 / 验证

```powershell
# 重新生成全部音频 + MANIFEST.json + README.md + LICENSE_CC0.txt（约 10 s）
D:\\szcz\\.venv\\Scripts\\python.exe scripts\\generate_gate3_audio.py

# 只验收已写盘文件（格式/时长/电平/循环接缝/sha256/文档），失败退出码 2
D:\\szcz\\.venv\\Scripts\\python.exe scripts\\generate_gate3_audio.py --verify-only
```

- 依赖：numpy（其余为 Python 标准库），不联网、不读取第三方素材。
- 可复现性：固定 seed，同一 numpy 版本重复运行生成字节级一致的 WAV
  （`--verify-only` 会比对 MANIFEST 中的 sha256）。
- 六条脚步的零延迟两两归一化互相关（依次为 1-2,1-3,…,5-6）：{all_corrs}
  （最大 {distinct.get('max_abs_correlation', 0.0):.2f}，说明六条并非同一素材的音量变体）。
- 频谱重心：{"; ".join(centroids)}。

## 6. 许可

本目录音频为**程序化合成作品**，由本项目依 **CC0 1.0 Universal**
（<https://creativecommons.org/publicdomain/zero/1.0/>）贡献至公共领域（CC0-dedicated）：
可复制、修改、分发、商业使用，无需署名（署名欢迎但非必需）。详见 `LICENSE_CC0.txt`。

## 7. 验收边界（诚实声明）

- 已做：数值验收（采样率/位深/通道/时长/峰值/RMS/削波/循环首尾差/接缝窗能量/结尾衰减/
  两两相关），全部由脚本从磁盘读回 WAV 后计算，数字见 `MANIFEST.json` 与生成命令输出。
- **未做**：人耳主观听感验收（本任务在无监听环境下执行，不写“已听感验收”）；Godot 运行时
  音频播放/循环接入验收（由 Godot 代码任务负责，本任务未修改任何 Godot 代码或场景）。
- 程序化合成声音不等同于真实馆内录音；“博物馆纪实”指用途与风格定位，不是实录采样。
"""


LICENSE_TEXT = """Gate3「博物馆纪实」程序化音频素材 —— CC0 1.0 通用（公共领域贡献）
Gate3 "Museum Documentary" Procedural Audio Assets — CC0 1.0 Universal (Public Domain Dedication)
================================================================================

一、来源 / Provenance
--------------------------------------------------------------------------------
本目录下所有 .wav 音频文件（ambient_museum_loop.wav、footstep_stone_01.wav 至
footstep_stone_06.wav）均由本项目自有的生成脚本 scripts/generate_gate3_audio.py，
使用 numpy 与 Python 标准库 wave 在本地程序化合成。全部合成参数（随机种子、采样率、
时长、目标电平、合成模型）记录于同目录 MANIFEST.json，可由该脚本逐字节复现
（同一 numpy 版本下 sha256 一致）。

生成过程不联网；音频中不包含任何第三方录音、采样包、采样库、音效库、音乐作品、
人声或可识别的第三方现场录音，也不包含上述内容的衍生片段。音频为纯数学合成信号
（噪声、正弦、包络、卷积混响），其“博物馆纪实”定位指用途与风格，不是真实馆内录音。

二、权利放弃 / Dedication
--------------------------------------------------------------------------------
在适用法律允许的最大范围内，本项目（D:\\szcz 项目）作为上述音频的唯一权利人，
依 CC0 1.0 Universal（https://creativecommons.org/publicdomain/zero/1.0/）
将上述音频无条件贡献至公共领域（CC0-dedicated / public domain dedication），
放弃包括署名权在内的全部相关权利。CC0 1.0 的法律文本见上述链接。

To the greatest extent permitted by applicable law, the project (the D:\\szcz project),
as the sole rights holder of the audio files listed above, dedicates these files to the
public domain under CC0 1.0 Universal (https://creativecommons.org/publicdomain/zero/1.0/),
waiving all rights, including attribution, to the fullest extent allowed by law.

三、你可以 / You may
--------------------------------------------------------------------------------
- 复制、修改、分发、商业使用、嵌入游戏或其它作品，无需署名（署名欢迎但非必需）。
- Copy, modify, distribute, and use commercially, without attribution
  (attribution is welcome but not required).

建议署名（可选）/ Suggested attribution (optional):
  "Museum ambience & stone footsteps — procedurally generated for the D:\\szcz project;
   CC0 1.0."

四、免责 / No warranty
--------------------------------------------------------------------------------
本音频按“现状”提供，不附带任何明示或默示担保。音频不含第三方权利，但使用者仍需
自行确认其使用场景与本地法律合规。
The audio is provided "as is", without warranty of any kind. It contains no third-party
rights, but users remain responsible for confirming that their use complies with local law.
"""


# ============================================================
# 7. 主流程
# ============================================================

def _print_measure_table(measurements: dict) -> None:
    print()
    header = (f"{'file':<28} {'ch':>2} {'dur_s':>8} {'peak_dBFS':>10} "
              f"{'rms_dBFS':>9} {'bytes':>8}  sha256[:16]")
    print(header)
    print("-" * len(header))
    all_assets = []
    if measurements.get("ambient"):
        all_assets.append(measurements["ambient"])
    all_assets.extend([m for m in measurements["footsteps"] if not m.get("missing")])
    for m in all_assets:
        print(f"{m['file']:<28} {m['channels']:>2} {m['duration_s']:>8.3f} "
              f"{m['peak_dbfs']:>10.3f} {m['rms_dbfs']:>9.3f} {m['bytes']:>8}  "
              f"{m['sha256'][:16]}")
    print()


def generate(out_dir: Path) -> int:
    print("=" * 78)
    print("Gate3 Museum Audio Generator (CC0) - procedural, no third-party samples")
    print("=" * 78)
    print(f"output      : {out_dir}")
    print(f"format      : {SAMPLE_RATE} Hz / {BIT_DEPTH}-bit PCM / RIFF WAVE")
    print(f"numpy       : {np.__version__}   python: {platform.python_version()}")
    out_dir.mkdir(parents=True, exist_ok=True)

    # [1/3] ambient
    print("\n[1/3] synthesizing ambient_museum_loop.wav (periodic, seamless loop) ...")
    ambient = synth_ambient()
    amb_path = out_dir / AMBIENT_FILENAME
    write_pcm16_wav(amb_path, ambient,
                    dither_rng=np.random.default_rng(int(AMBIENT_SPEC["seed"]) + 100_000))
    print(f"      wrote {amb_path.name}: {amb_path.stat().st_size} bytes")

    # [2/3] footsteps
    print("\n[2/3] synthesizing 6 stone footsteps ...")
    for spec in FOOTSTEP_SPECS:
        y = synth_footstep(spec)
        path = out_dir / f"footstep_stone_{spec.index:02d}.wav"
        write_pcm16_wav(path, y, dither_rng=np.random.default_rng(spec.seed + 100_000),
                        zero_edges=True)
        print(f"      wrote {path.name}: {path.stat().st_size} bytes  "
              f"({spec.duration_s:.2f} s target, peak {spec.peak_dbfs:+.1f} dBFS)")

    # [3/3] 从磁盘复测 -> 验收 -> 生成清单/文档
    print("\n[3/3] re-measuring written files, verifying, writing manifest/README/LICENSE ...")
    measurements = measure_all(out_dir)
    result = verify_assets(out_dir, measurements=measurements, require_docs=False)
    _print_measure_table(measurements)

    amb = measurements["ambient"]
    loop = amb["loop"]
    seam = amb["seam_window"]
    print("loop seam verification (ambient):")
    print(f"  first/last sample delta   : {loop['first_last_delta_lsb']:.2f} LSB "
          f"({loop['first_last_delta_dbfs']:.1f} dBFS)")
    print(f"  adjacent delta median/99.9%: {loop['median_adjacent_delta_lsb']:.2f} / "
          f"{loop['p999_adjacent_delta_lsb']:.2f} LSB")
    print(f"  seam 20ms window RMS      : {seam['seam_20ms_rms_dbfs']:.2f} dBFS "
          f"(typical 10ms window: {seam['median_10ms_window_rms_dbfs']:.2f} dBFS, "
          f"diff {seam['difference_db']:+.2f} dB)")
    print()

    if not result["ok"]:
        failed = [c for c in result["checks"] if not c["ok"]]
        print(f"VERIFICATION FAILED: {len(failed)} check(s) failed")
        print(_fmt_check_table(failed))
        return 2

    manifest = build_manifest(measurements)
    manifest_path = out_dir / MANIFEST_FILENAME
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                             encoding="utf-8")
    readme_path = out_dir / README_FILENAME
    readme_path.write_text(render_readme(manifest), encoding="utf-8")
    license_path = out_dir / LICENSE_FILENAME
    license_path.write_text(LICENSE_TEXT, encoding="utf-8")

    print("docs written:")
    print(f"  {manifest_path}  ({manifest_path.stat().st_size} bytes)")
    print(f"  {readme_path}  ({readme_path.stat().st_size} bytes)")
    print(f"  {license_path}  ({license_path.stat().st_size} bytes)")

    # 最终再复验一次文档齐全 + 约束（ensure docs 落盘后仍通过）
    final = verify_assets(out_dir, measurements=measurements)
    passed = sum(1 for c in final["checks"] if c["ok"])
    total = len(final["checks"])
    if not final["ok"]:
        print(f"\nVERIFICATION FAILED after writing docs: {passed}/{total}")
        print(_fmt_check_table([c for c in final["checks"] if not c["ok"]]))
        return 2

    all_assets = [amb] + [m for m in measurements["footsteps"] if not m.get("missing")]
    total_bytes = sum(m["bytes"] for m in all_assets)
    print()
    print(f"OK: {len(all_assets)} WAV files, {total_bytes} bytes total; "
          f"{passed}/{total} checks PASS")
    print("Ambient loop is sample-exact periodic (see numbers above).")
    print("Next: run with --verify-only to re-check files on disk at any time.")
    return 0


def verify_only(out_dir: Path) -> int:
    print("=" * 78)
    print("Gate3 Museum Audio — verify-only (read from disk, no writes)")
    print("=" * 78)
    print(f"directory   : {out_dir}")
    manifest_path = out_dir / MANIFEST_FILENAME
    if not manifest_path.exists():
        print(f"[FAIL] {MANIFEST_FILENAME} not found under {out_dir}")
        return 2
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001 - 报告解析错误即可
        print(f"[FAIL] cannot parse {MANIFEST_FILENAME}: {exc}")
        return 2

    measurements = measure_all(out_dir)
    _print_measure_table(measurements)
    if measurements.get("ambient"):
        loop = measurements["ambient"]["loop"]
        seam = measurements["ambient"]["seam_window"]
        print("loop seam verification (ambient):")
        print(f"  first/last sample delta   : {loop['first_last_delta_lsb']:.2f} LSB "
              f"({loop['first_last_delta_dbfs']:.1f} dBFS)")
        print(f"  adjacent delta median/99.9%: {loop['median_adjacent_delta_lsb']:.2f} / "
              f"{loop['p999_adjacent_delta_lsb']:.2f} LSB")
        print(f"  seam 20ms window RMS      : {seam['seam_20ms_rms_dbfs']:.2f} dBFS "
              f"(typical 10ms window: {seam['median_10ms_window_rms_dbfs']:.2f} dBFS, "
              f"diff {seam['difference_db']:+.2f} dB)")
        print()

    result = verify_assets(out_dir, manifest=manifest, compare_manifest=True,
                           measurements=measurements)
    failed = [c for c in result["checks"] if not c["ok"]]
    passed = len(result["checks"]) - len(failed)
    print(f"checks: {passed}/{len(result['checks'])} PASS")
    if failed:
        print("failed checks:")
        print(_fmt_check_table(failed))
        return 2
    print("OK: all checks PASS (format, duration, levels, loop seam, no clipping, "
          "sha256 vs manifest, docs).")
    return 0


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(
        description="Gate3 博物馆纪实 CC0 程序化音频生成 / 验证",
    )
    parser.add_argument("--out-dir", default=str(DEFAULT_OUT_DIR),
                        help=f"输出目录（默认 {DEFAULT_OUT_DIR}）")
    parser.add_argument("--verify-only", action="store_true",
                        help="只读取已写盘文件复测并对照 MANIFEST.json，不生成/不覆盖任何文件")
    args = parser.parse_args(argv)
    out_dir = Path(args.out_dir).resolve()
    try:
        if args.verify_only:
            return verify_only(out_dir)
        return generate(out_dir)
    except Exception as exc:  # noqa: BLE001 - 顶层兜底：打印堆栈便于排查
        import traceback
        print(f"[ERROR] {exc}", file=sys.stderr)
        traceback.print_exc()
        return 1


if __name__ == "__main__":
    sys.exit(main())
