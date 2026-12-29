class_name LagerPlan
# Maße des Lagers, lokal (Front -Z, Mitte = Mitte des Gebäudes). [x, z, Breite, Tiefe, Höhe, Unterkante]
const W := 20.0
const D_ := 17.0
const H := 6.6
const BOXES := [[0, 8.3, 20, 0.4, 6.6, 0], [-9.8, 0, 0.4, 17, 6.6, 0], [9.8, 0, 0.4, 17, 6.6, 0], [-6.25, -8.3, 7.5, 0.4, 6.6, 0], [6.25, -8.3, 7.5, 0.4, 6.6, 0], [0, -8.3, 5, 0.4, 2.8, 3.8]]
const GATE := [0, -8.3, 5, 0.4, 3.8, 0]
const POINTS := {"door": Vector3(0, 0, -9.9), "fridge": Vector3(5.5, 0, 6.6), "safe": Vector3(-6.5, 0, 6.6), "rack": Vector3(0, 0, 3.4), "bench": Vector3(8.4, 0, -2), "park": Vector3(0, 0, -14.1), "in": Vector3(0, 0, 0)}
const TUBS := [Vector3(3, 1, 7.7), Vector3(4, 1, 7.7), Vector3(5, 1, 7.7), Vector3(6, 1, 7.7), Vector3(3, 1.9, 7.7), Vector3(4, 1.9, 7.7), Vector3(5, 1.9, 7.7), Vector3(6, 1.9, 7.7)]
const LAMPS := [Vector3(0, 4.6, -2), Vector3(5.5, 2.5, 6), Vector3(-5.5, 2.5, 6)]
