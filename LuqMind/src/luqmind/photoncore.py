from __future__ import annotations

from dataclasses import dataclass
import math
from typing import Protocol

import numpy as np


class OpticalBackend(Protocol):
    def execute(self, inputs: np.ndarray, phase_matrix: np.ndarray) -> np.ndarray:
        ...


@dataclass(frozen=True)
class PhotonCoreConfig:
    lanes: int = 8
    wavelengths: int = 4
    phase_noise_std: float = 0.0
    detector_noise_std: float = 0.0
    insertion_loss_db: float = 0.0
    seed: int = 7

    def validate(self) -> None:
        if self.lanes < 2 or self.lanes & (self.lanes - 1):
            raise ValueError("lanes must be a power of two greater than one")
        if self.wavelengths < 1:
            raise ValueError("wavelengths must be positive")
        if self.phase_noise_std < 0 or self.detector_noise_std < 0:
            raise ValueError("noise values cannot be negative")
        if self.insertion_loss_db < 0:
            raise ValueError("insertion loss cannot be negative")


class NumpyOpticalBackend:
    def __init__(self, config: PhotonCoreConfig):
        config.validate()
        self.config = config
        self.rng = np.random.default_rng(config.seed)

    def execute(self, inputs: np.ndarray, phase_matrix: np.ndarray) -> np.ndarray:
        x = np.asarray(inputs, dtype=np.complex128)
        phases = np.asarray(phase_matrix, dtype=np.float64)
        if x.shape[-1] != self.config.lanes:
            raise ValueError("input width does not match configured lanes")
        if phases.shape != (self.config.lanes, self.config.lanes):
            raise ValueError("phase matrix shape mismatch")
        perturbed = phases + self.rng.normal(0.0, self.config.phase_noise_std, phases.shape)
        transfer = np.exp(1j * perturbed) / math.sqrt(self.config.lanes)
        field = x @ transfer
        power = np.abs(field) ** 2
        loss = 10.0 ** (-self.config.insertion_loss_db / 10.0)
        power *= loss
        if self.config.detector_noise_std:
            power += self.rng.normal(0.0, self.config.detector_noise_std, power.shape)
        return np.maximum(power, 0.0)


class PhotonCore:
    def __init__(self, config: PhotonCoreConfig | None = None, backend: OpticalBackend | None = None):
        self.config = config or PhotonCoreConfig()
        self.config.validate()
        self.backend = backend or NumpyOpticalBackend(self.config)

    def matmul(self, inputs: np.ndarray, weights: np.ndarray) -> np.ndarray:
        x = np.asarray(inputs, dtype=np.float64)
        w = np.asarray(weights, dtype=np.float64)
        if x.ndim < 1 or w.ndim != 2 or x.shape[-1] != w.shape[0]:
            raise ValueError("incompatible matrix dimensions")
        if w.shape[0] != self.config.lanes or w.shape[1] != self.config.lanes:
            raise ValueError("prototype currently supports square lane-sized transforms")
        phase = np.angle(np.exp(1j * w))
        measured_power = self.backend.execute(x.astype(np.complex128), phase)
        signed = np.sign(x @ w)
        return np.sqrt(measured_power) * signed

    def health(self) -> dict[str, object]:
        return {
            "backend": type(self.backend).__name__,
            "lanes": self.config.lanes,
            "wavelengths": self.config.wavelengths,
            "hardware_connected": not isinstance(self.backend, NumpyOpticalBackend),
            "production_ready": False,
        }
