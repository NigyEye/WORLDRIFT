"""Пакует яркость Grass001 для общего слоя берегов."""
from pathlib import Path

import numpy as np

from pack_riparian_pbr_pilot import store_payload
from riparian_ground_detail import source_grain

if __name__ == "__main__":
    grain = source_grain("Grass001")
    assert grain.shape == (384, 384)
    output = Path(__file__).resolve().parents[2] / "src/client/RiparianValley"
    store_payload(output, "BankGrain", np.clip(grain * 148, 0, 255).astype("uint8").tobytes())
