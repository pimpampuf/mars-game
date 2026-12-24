"""Lädt echte Mars-Daten rund um den Landeplatz (Gale-Krater) in einen Ordner außerhalb des
Projekts. Schon Vorhandenes wird übersprungen.
Aufruf: python -I tools/mars/fetch.py <Ordner>
Braucht: rasterio, numpy, scipy
"""
import os
import sys
import time
from concurrent.futures import ThreadPoolExecutor

os.environ.update(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR", CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",
                  GDAL_HTTP_MULTIPLEX="YES", GDAL_HTTP_VERSION="2", GDAL_CACHEMAX="1024",
                  GDAL_HTTP_MERGE_CONSECUTIVE_RANGES="YES", GTIFF_DIRECT_IO="YES",
                  GDAL_HTTP_MAX_RETRY="5", GDAL_HTTP_RETRY_DELAY="1")
import numpy as np
import rasterio
from rasterio.enums import Resampling
from rasterio.windows import Window, from_bounds

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from relief import EAST as CX, NORTH as CY, ndimage

BASE = "/vsicurl/https://asc-pds-services.s3.us-west-2.amazonaws.com/mosaic/"
DEM = BASE + "Mars/MSL/MSL_Gale_DEM_Mosaic_1m_v3.tif"
COLOR = BASE + "Mars/MSL/MSL_Gale_HiRISE-LRGB_78quads_sharp_cog.tif"
# Bewusst nicht die feinere HRSC-Karte: Die steht unter CC BY-SA, MOLA ist gemeinfrei.
FAR_DEM = BASE + "Mars_MGS_MOLA_DEM_mosaic_global_463m.tif"
FAR_COLOR = BASE + "Mars_Viking_MDIM21_ClrMosaic_global_232m.tif"
THREADS = 24


def rows(path, first, step, count, x0=0, width=None, average=1):
    """Einzelne Zeilen parallel laden: Die Datei ist zeilenweise gepackt."""
    def part(k):
        with rasterio.open(path) as d:
            w = width or d.width
            out = []
            for r in range(k, count, THREADS):
                row = first + r * step
                if 0 <= row < d.height:
                    line = d.read(1, window=Window(x0, row, w, 1))[0].astype(np.float32)
                    line[line < -30000] = np.nan
                else:
                    line = np.full(w, np.nan, np.float32)
                line = line[:w // average * average].reshape(-1, average)
                good = np.isfinite(line)
                line = np.where(good.any(1), np.where(good, line, 0).sum(1) / np.maximum(good.sum(1), 1), np.nan)
                out.append((r, line.astype(np.float32)))
            return out
    with ThreadPoolExecutor(THREADS) as pool:
        result = [x for p in pool.map(part, range(THREADS)) for x in p]
    return np.stack([line for _, line in sorted(result, key=lambda t: t[0])])


def near_heights():
    """1 m, 3,2 x 3,2 km."""
    return rows(DEM, round(-244781 - CY) - 1600, 1, 3200, round(CX - 8127993) - 1600, 3200)


def wide_heights():
    """8 m, 20 km Nord-Süd, ganze Breite der Quelle. Spalte 0 liegt bei x = 8127993."""
    return rows(DEM, round(-244781 - CY) - 10000, 8, 2500, average=8)


def all_heights():
    """32 m, alles, was die Quelle hat."""
    return rows(DEM, 0, 32, 1795, average=32)


def far_heights():
    """Rund 330 x 330 km um den Landeplatz, aus 463 m je Bildpunkt auf 200 m umgerechnet."""
    with rasterio.open(FAR_DEM) as d:
        pixel = d.transform.a
        col, row = ~d.transform * (CX, CY)
    first_col, first_row = int(col) - 370, int(row) - 370
    rough = rows(FAR_DEM, first_row, 1, 742, first_col, 742)
    at = (np.arange(1660) - 829.5) * 200 / pixel - 0.5
    return ndimage.map_coordinates(rough, np.meshgrid(row - first_row + at, col - first_col + at, indexing="ij"), order=3)


def color(half, pixel):
    """Satellitenbild, mittig um den Landeplatz. Wo es keines gibt, bleibt es schwarz."""
    n = round(2 * half / pixel)
    out = np.zeros((3, n, n), np.uint8)
    with rasterio.open(COLOR) as d:
        b = d.bounds
        i0, i1 = [int(np.clip(round((x - CX + half) / pixel), 0, n)) for x in (b.left, b.right)]
        j0, j1 = [int(np.clip(round((CY + half - y) / pixel), 0, n)) for y in (b.top, b.bottom)]
        w = from_bounds(CX - half + i0 * pixel, CY + half - j1 * pixel,
                        CX - half + i1 * pixel, CY + half - j0 * pixel, d.transform)
        out[:, j0:j1, i0:i1] = d.read(window=w, out_shape=(3, j1 - j0, i1 - i0), resampling=Resampling.average)
    return out


def far_color():
    with rasterio.open(FAR_COLOR) as d:
        col, row = ~d.transform * (CX, CY)
        def part(k):
            with rasterio.open(FAR_COLOR) as f:
                return [(r, f.read(window=Window(round(col) - 500, round(row) - 500 + r, 1000, 1))[:, 0]) for r in range(k, 1000, THREADS)]
        with ThreadPoolExecutor(THREADS) as pool:
            lines = [x for p in pool.map(part, range(THREADS)) for x in p]
    return np.stack([line for _, line in sorted(lines, key=lambda t: t[0])], 1)


JOBS = {
    "near_heights": near_heights,
    "wide_heights": wide_heights,
    "all_heights": all_heights,
    "far_heights": far_heights,
    "near_color": lambda: color(528, 0.25),
    "mid_color": lambda: color(1600, 0.75),
    "wide_color": lambda: color(6400, 3.0),
    "far_color": far_color,
}

if __name__ == "__main__":
    folder = sys.argv[1]
    os.makedirs(folder, exist_ok=True)
    for name in sys.argv[2:] or JOBS:
        path = os.path.join(folder, name + ".npy")
        if os.path.exists(path):
            continue
        start = time.time()
        data = JOBS[name]()
        np.save(path, data)
        print(f"{name} {data.shape} {time.time() - start:.0f} s", flush=True)
