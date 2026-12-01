#!/usr/bin/env python3
"""Analytic orthographic shadow coverage model. NOT a GPU benchmark.
Geometry follows pinned Godot scene cull and Nitro Wheelz 01B fit; ignores texel
snapping, angular padding and driver differences. Standard library only.
"""
import csv
import math
import sys
import unittest

FOCUS = (31 * 36 + 76 * 76) / math.hypot(36, 76)


def estimate(width, height, zoom, atlas=4096, far=320.0, near=0.05):
    if min(width, height, atlas) <= 0 or not 0.72 <= zoom <= 1.15 or far <= near:
        raise ValueError('invalid camera or atlas')
    aspect = width / height
    base = 72.0 if height > width else 86.4
    k = lambda z: (base / z / 2) ** 2 * (1 + aspect ** 2)
    radius_target = math.sqrt(FOCUS ** 2 + k(0.72))
    split_span = min(far - near, 2 * math.sqrt(max(radius_target ** 2 - k(zoom), 0)))
    r_near = math.sqrt(k(zoom) + (split_span / 2) ** 2)
    r_full = math.sqrt(k(zoom) + ((far - near) / 2) ** 2)
    split_end = near + split_span
    t = min(1.0, max(0.0, FOCUS / split_end))
    return dict(width=width, height=height, zoom=zoom, atlas=atlas,
                focus_m=FOCUS, near_end_m=split_end, near_radius_m=r_near,
                full_radius_m=r_full, two_fine_cm=200*r_near/atlas,
                two_coarse_cm=400*r_near/atlas, square_full_cm=200*r_full/atlas,
                square_fitted_cm=200*r_near/atlas,
                far_mix_at_focus=t*t*(3-2*t),
                full_square_coarse_gain=2*r_near/r_full,
                full_square_fine_gain=r_near/r_full,
                d16_mib=atlas**2*2/2**20)


class ProjectionChecks(unittest.TestCase):
    def test_fitted_square_keeps_fine_doubles_coarse_density(self):
        for w,h in [(960,540),(540,960),(1080,2400),(1920,1080),(2560,1080)]:
            for z in (1.15, 1, .82, .72):
                a=estimate(w,h,z)
                self.assertAlmostEqual(a['square_fitted_cm'],a['two_fine_cm'])
                self.assertAlmostEqual(a['square_fitted_cm']*2,a['two_coarse_cm'])
    def test_zoom_fit_preserves_radius_when_not_clipped(self):
        for w,h in [(960,540),(1080,2400)]:
            radii=[estimate(w,h,z)['near_radius_m'] for z in (1.15,1,.82,.72)]
            self.assertLess(max(radii)-min(radii),1e-8)
    def test_full_square_not_universal_win(self):
        a=estimate(1080,2400,.72)
        self.assertLess(a['full_square_fine_gain'],1)
        self.assertLess(a['full_square_coarse_gain'],2)
    def test_long_far_negative_control(self):
        self.assertLess(estimate(1080,2400,1.15,far=4000)['full_square_coarse_gain'],1)
    def test_8k_16k_memory(self):
        self.assertEqual(estimate(960,540,1,8192)['d16_mib'],128)
        self.assertEqual(estimate(960,540,1,16384)['d16_mib'],512)
    def test_mix_at_widest_focus(self):
        self.assertAlmostEqual(estimate(960,540,.72)['far_mix_at_focus'],.5,delta=.001)
    def test_fit_never_exceeds_far(self):
        self.assertLessEqual(estimate(960,540,.72,far=100)['near_end_m'],100)
    def test_reject_invalid(self):
        with self.assertRaises(ValueError): estimate(0,540,1)

if __name__=='__main__':
    if '--test' in sys.argv:
        unittest.main(argv=[sys.argv[0]],verbosity=2)
    else:
        rows=[estimate(w,h,z) for w,h in [(960,540),(540,960),(1080,2400),(1920,1080),(2560,1080)] for z in (1.15,1,.82,.72)]
        writer=csv.DictWriter(sys.stdout,fieldnames=list(rows[0]))
        writer.writeheader()
        for row in rows: writer.writerow({k:round(v,6) if isinstance(v,float) else v for k,v in row.items()})
