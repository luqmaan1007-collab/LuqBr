import numpy as np
import pytest

from luqmind.photoncore import PhotonCore, PhotonCoreConfig


def test_photoncore_shape_and_health():
    engine = PhotonCore(PhotonCoreConfig(lanes=4, wavelengths=2))
    output = engine.matmul(np.ones((3, 4)), np.eye(4))
    assert output.shape == (3, 4)
    assert engine.health()["production_ready"] is False


def test_invalid_lane_count():
    with pytest.raises(ValueError):
        PhotonCoreConfig(lanes=3).validate()


def test_dimension_mismatch():
    engine = PhotonCore(PhotonCoreConfig(lanes=4))
    with pytest.raises(ValueError):
        engine.matmul(np.ones((2, 3)), np.eye(4))
