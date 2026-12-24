"""Macht aus echten Bewegungsaufnahmen die Tabellen in scripts/gait_data.gd.

Aufruf: python bake_gait.py <Ordner cmu-mocap> <Projektordner>
Quelle: https://github.com/una-dinosauria/cmu-mocap (BVH-Fassung der CMU-Datenbank, frei
nutzbar). The data used in this project was obtained from mocap.cs.cmu.edu. The database
was created with funding from NSF EIA-0196217.
Alle Schritte aller Aufnahmen werden gemittelt, links und rechts gespiegelt zusammengelegt
und mit wenigen Schwingungen angenähert. Das ergibt weiche Schleifen ohne Naht.
"""
import os
import sys

import numpy as np

WALK = ["007/07_01", "007/07_02", "008/08_01", "035/35_01", "002/02_01"]
RUN = ["035/35_17", "035/35_18", "035/35_19", "035/35_20", "035/35_21", "035/35_22", "016/16_45", "009/09_01",
       "009/09_02", "009/09_05"]
UNIT = 0.056444  # Längeneinheit der CMU-Daten in Metern
DT = 1.0 / 120.0
STEPS = 24
FLIP = np.diag([-1.0, 1.0, -1.0])  # die Aufnahmen schauen nach +Z, das Spiel nach -Z
MIRROR_MOVE, MIRROR_TURN = np.array([-1.0, 1, 1]), np.array([1.0, -1, -1])


def rotation(axis, degrees):
    a = np.radians(degrees)
    c, s, o, i = np.cos(a), np.sin(a), np.zeros_like(a), np.ones_like(a)
    m = {"X": [[i, o, o], [o, c, -s], [o, s, c]], "Y": [[c, o, s], [o, i, o], [-s, o, c]], "Z": [[c, -s, o], [s, c, o], [o, o, i]]}
    return np.moveaxis(np.array(m[axis]), 2, 0)


class Clip:
    """Eine Aufnahme mit Lage und Drehung aller Gelenke in der Welt."""

    def __init__(self, path):
        lines = open(path).read().split("\n")
        joints, stack, at = [], [], 0
        while not lines[at].startswith("MOTION"):
            word = lines[at].split()
            if word and word[0] in ("ROOT", "JOINT", "End"):
                name = stack[-1]["name"] + "End" if word[0] == "End" else word[1]
                joints.append({"name": name, "parent": stack[-1]["name"] if stack else None, "channels": []})
                stack.append(joints[-1])
            elif word and word[0] == "OFFSET":
                stack[-1]["offset"] = np.array([float(v) for v in word[1:4]]) * UNIT
            elif word and word[0] == "CHANNELS":
                stack[-1]["channels"] = word[2:]
            elif word and word[0] == "}":
                stack.pop()
            at += 1
        count = int(lines[at + 1].split()[1])
        # Bild 0 ist die Grundhaltung mit ausgestreckten Armen.
        data = np.array([[float(v) for v in line.split()] for line in lines[at + 3:at + 3 + count]])[1:]
        self.count, self.turn, self.place, self.offset = len(data), {}, {}, {j["name"]: j["offset"] for j in joints}
        column = 0
        for joint in joints:
            turn, move = np.tile(np.eye(3), (self.count, 1, 1)), np.tile(joint["offset"], (self.count, 1))
            for channel in joint["channels"]:
                if channel.endswith("position"):
                    move[:, "XYZ".index(channel[0])] += data[:, column] * UNIT
                else:
                    turn = turn @ rotation(channel[0], data[:, column])
                column += 1
            if joint["parent"]:
                base = self.turn[joint["parent"]]
                turn, move = base @ turn, self.place[joint["parent"]] + np.einsum("nij,nj->ni", base, move)
            self.turn[joint["name"]], self.place[joint["name"]] = turn, move
        # Gleichmäßige Bahn über dem Boden, daraus Blickrichtung und Tempo
        time = np.arange(self.count) * DT
        fit = np.polyfit(time, self.place["Hips"][:, [0, 2]], 2 if self.count > 200 else 1)
        self.path = np.vstack([np.polyval(fit[:, i], time) for i in (0, 1)]).T
        self.velocity = np.gradient(self.path, DT, axis=0)

    def contacts(self, side):
        """Zeiten, in denen der Fuß steht."""
        toe, ankle = self.place[side + "ToeBase"], self.place[side + "Foot"]
        low = np.minimum(toe[:, 1] - np.percentile(toe[:, 1], 3), ankle[:, 1] - np.percentile(ankle[:, 1], 3))
        kernel = np.exp(-0.5 * (np.arange(-6, 7) / 1.5) ** 2)

        def pace(p):
            smooth = np.vstack([np.convolve(np.pad(p[:, i], 6, "edge"), kernel / kernel.sum(), "valid") for i in range(3)]).T
            return np.linalg.norm(np.gradient(smooth, DT, axis=0), axis=1)

        limit = 0.32 * np.linalg.norm(self.velocity, axis=1).mean() + 0.1
        down = (np.minimum(pace(toe), pace(ankle)) < limit) & (low < 0.05)
        edges = np.flatnonzero(np.diff(np.concatenate(([0], down.astype(int), [0]))))
        spans = []
        for a, b in zip(edges[::2], edges[1::2]):
            if spans and a - spans[-1][1] < 8:
                spans[-1][1] = b
            elif b - a > 5:
                spans.append([a, b])
        return spans

    def phase(self):
        """0 = rechter Fuß setzt auf, 0,5 = linker."""
        events = sorted([(a, 0.0) for a, _ in self.contacts("Right") if a > 0] + [(a, 0.5) for a, _ in self.contacts("Left") if a > 0])
        times = np.array([e[0] for e in events], float)
        values = events[0][1] + 0.5 * np.arange(len(events))
        first, last = 0.5 / (times[1] - times[0]), 0.5 / (times[-1] - times[-2])
        i = np.arange(self.count, dtype=float)
        phase = np.interp(i, times, values)
        phase = np.where(i < times[0], values[0] + (i - times[0]) * first, phase)
        phase = np.where(i > times[-1], values[-1] + (i - times[-1]) * last, phase)
        return phase, (i > times[0] - 0.35 / first) & (i < times[-1] + 0.35 / last)

    def measure(self):
        """Alles im Körper-Koordinatensystem des Spiels: rechts +X, oben +Y, vorn -Z."""
        f = self.velocity / np.linalg.norm(self.velocity, axis=1)[:, None]
        m = np.zeros((self.count, 3, 3))
        m[:, 0, 0], m[:, 0, 2], m[:, 1, 1], m[:, 2, 0], m[:, 2, 2] = -f[:, 1], f[:, 0], 1, -f[:, 0], -f[:, 1]
        floor = min(np.percentile(self.place[s + "ToeBase"][:, 1], 2) for s in ("Left", "Right"))
        leg = np.linalg.norm(self.offset["LeftLeg"]) + np.linalg.norm(self.offset["LeftFoot"])

        def place(name):
            p = self.place[name] - np.column_stack((self.path[:, 0], np.full(self.count, floor), self.path[:, 1]))
            return np.einsum("nij,nj->ni", m, p)

        def turned(name):
            r = m @ self.turn[name] @ FLIP
            return np.degrees(np.column_stack((np.arcsin(np.clip(-r[:, 1, 2], -1, 1)), np.arctan2(r[:, 0, 2], r[:, 2, 2]),
                                               np.arctan2(r[:, 1, 0], r[:, 1, 1]))))

        def tilt(v):
            return np.degrees(np.unwrap(np.arctan2(v[:, 1], -v[:, 2])))[:, None]

        def unit(v):
            return v / np.linalg.norm(v, axis=1)[:, None]

        sides = []
        for side in ("Right", "Left"):
            flip = np.ones(3) if side == "Right" else MIRROR_MOVE
            ankle, ball, tip, shoulder, elbow, wrist = [place(side + n) * flip for n in
                                                        ("Foot", "ToeBase", "ToeBaseEnd", "Arm", "ForeArm", "Hand")]
            sides.append(np.hstack((ball[:, 1:] / leg, tilt(ball - ankle), tilt(tip - ball), unit(elbow - shoulder), unit(wrist - elbow))))
        middle = np.hstack((place("Hips") / leg, turned("Hips"), turned("Spine1"), turned("Head")))
        return sides, middle


def waves(phase, order):
    return np.column_stack([np.ones(len(phase))] + [f(2 * np.pi * n * phase) for n in range(1, order + 1) for f in (np.cos, np.sin)])


def average(folder, names):
    a_side, b_side, a_mid, b_mid = [], [], [], []
    mirror = np.concatenate((MIRROR_MOVE, MIRROR_TURN, MIRROR_TURN, MIRROR_TURN))
    for name in names:
        clip = Clip(os.path.join(folder, "data", name + ".bvh"))
        phase, good = clip.phase()
        sides, middle = clip.measure()
        for side, shift in zip(sides, (0.0, 0.5)):
            a_side.append(waves(phase[good] - shift, 7))
            b_side.append(side[good])
        a_mid += [waves(phase[good], 4), waves(phase[good] + 0.5, 4)]
        b_mid += [middle[good], middle[good] * mirror]
    at = np.arange(STEPS) / STEPS
    side = waves(at, 7) @ np.linalg.lstsq(np.vstack(a_side), np.vstack(b_side), rcond=None)[0]
    middle = waves(at, 4) @ np.linalg.lstsq(np.vstack(a_mid), np.vstack(b_mid), rcond=None)[0]
    return side, middle


def write(folder, project):
    out = ["class_name GaitData", "extends RefCounted", "## Gang und Lauf echter Menschen, erzeugt von tools/gait/bake_gait.py. Nicht von Hand ändern.",
           "## Ein Doppelschritt je Tabelle, er beginnt, wenn der rechte Fuß aufsetzt. Fuß und Arm gelten für",
           "## rechts, links ist gespiegelt und einen halben Doppelschritt versetzt.",
           "## Winkel in Grad (x nicken, y drehen, z neigen), Strecken in Beinlängen, vorn ist -Z.", ""]
    for name, clips, flat in (("WALK", WALK, (0.10, 0.38)), ("RUN", RUN, (0.03, 0.13))):
        side, middle = average(folder, clips)
        at = np.arange(STEPS) / STEPS
        standing = (at >= flat[0]) & (at <= flat[1])
        side[:, 0] -= side[standing, 0].min()
        side[:, 2] -= np.median(side[standing, 2])  # Fuß flach = 0
        side[:, 3] -= np.median(side[standing, 3])
        middle[:, :3] -= middle[:, :3].mean(axis=0)
        out.append(f"const {name} := {{")
        for key, columns, digits in (("ball_y", side[:, 0], 3), ("ball_z", side[:, 1], 3), ("foot", side[:, 2], 1), ("toe", side[:, 3], 1)):
            out.append(f'\t"{key}": [' + ", ".join(f"{v:.{digits}f}" for v in columns) + "],")
        for key, columns, digits in (("arm", side[:, 4:7], 3), ("forearm", side[:, 7:10], 3), ("hips_move", middle[:, :3], 3),
                                     ("hips", middle[:, 3:6], 1), ("chest", middle[:, 6:9], 1), ("head", middle[:, 9:12], 1)):
            rows = [", ".join("Vector3(" + ", ".join(f"{v:.{digits}f}" for v in row) + ")" for row in columns[i:i + 4])
                    for i in range(0, STEPS, 4)]
            out.append(f'\t"{key}": [\n\t\t' + ",\n\t\t".join(rows) + "],")
        out.append("}")
    with open(os.path.join(project, "scripts", "gait_data.gd"), "w") as file:
        file.write("\n".join(out) + "\n")
    print("gait_data.gd geschrieben")


write(sys.argv[1], sys.argv[2])
