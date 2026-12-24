"""Compact C2 deformation for a broad river bay, independent of Blender.

Use the SAME map on bed, shores, outer soil and water to retain shared seams.
Rocks must stay rigid and be reseated; joined grass must be rebuilt/rechecked.
The continuous map cannot fold. Its sampled triangles still require mesh QA.
"""
from dataclasses import dataclass
import math

# max |d(1-u*u)^3 / du| for |u|<1, attained at |u|=1/sqrt(5).
MAX_KERNEL_SLOPE = 96.0 / (25.0 * math.sqrt(5.0))


def kernel(value):
    if abs(value) >= 1.0:
        return 0.0
    return (1.0 - value * value) ** 3


def kernel_derivative(value):
    if abs(value) >= 1.0:
        return 0.0
    return -6.0 * value * (1.0 - value * value) ** 2


@dataclass(frozen=True)
class RiverBayWarp:
    center_x: float = -70.0
    center_y: float = 32.0
    radius_x: float = 38.0
    radius_y: float = 36.0
    outward_distance: float = 10.0

    def __post_init__(self):
        values = (self.center_x, self.center_y, self.radius_x,
                  self.radius_y, self.outward_distance)
        if not all(math.isfinite(value) for value in values):
            raise ValueError('Bay parameters must be finite')
        if self.radius_x <= 0 or self.radius_y <= 0:
            raise ValueError('Bay radii must be positive')
        if self.minimum_continuous_jacobian <= .2:
            raise ValueError('Bay deformation is too strong; preserve a positive Jacobian margin')

    @property
    def minimum_continuous_jacobian(self):
        return 1.0 - abs(self.outward_distance) * MAX_KERNEL_SLOPE / self.radius_x

    def displacement(self, x, y):
        return -self.outward_distance * kernel((x - self.center_x) / self.radius_x) * kernel((y - self.center_y) / self.radius_y)

    def point(self, x, y, z):
        return x + self.displacement(x, y), y, z

    def jacobian(self, x, y):
        return 1.0 - self.outward_distance / self.radius_x * kernel_derivative((x - self.center_x) / self.radius_x) * kernel((y - self.center_y) / self.radius_y)
