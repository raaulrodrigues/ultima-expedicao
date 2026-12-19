# Observador: figura alta e magra (~9 studs), braços longos, cabeça com um olho roxo emissivo.
# Em studs, olhando para +Y no Blender (vira -Z / LookVector no Roblox). Lado direito = +X.
# Armature (17 ossos): Root > Hips > Spine > Chest > Head; braços e pernas com 3 ossos cada.
# Ações: Parado (loop), Andar (loop), Atacar.
import random
from mathutils import Matrix, Quaternion

exec(open("C:/Users/raaul/OneDrive/Documentos/UltimaExpedicao/assets/blender/scripts/common.py").read())

rng = random.Random(3)
reset_scene()
sc = bpy.context.scene
sc.render.fps = 30

MAT_PELE = material("PeleObservador", PALETTE["PeleObservador"], roughness=0.7)
MAT_OLHO = material("OlhoRoxo", PALETTE["CristalRoxo"], emission=5.0, roughness=0.2)
MAT_CRISTAL = material("CristalRoxo", PALETTE["CristalRoxo"], emission=0.6, roughness=0.25)

PARTS = []


def part(name, bm, mat, group):
    ob = mesh_object(name, bm, mat)
    vg = ob.vertex_groups.new(name=group)
    vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    PARTS.append((ob, mat))
    return ob


def blob(center, sx, sy, sz, segs=10, rings=6, jitter=0.04):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    for v in bm.verts:
        j = 1 + rng.uniform(-jitter, jitter)
        v.co = Vector((v.co.x * sx * j, v.co.y * sy * j, v.co.z * sz * j)) + Vector(center)
    return bm


def limb(p0, p1, r0, r1, sides=6, bulge=1.0):
    """Prisma afunilado de p0 a p1 com um anel no meio (bulge > 1 engrossa o meio)."""
    bm = bmesh.new()
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0).normalized()
    up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0))
    u = d.cross(up).normalized()
    w = d.cross(u).normalized()
    rings = []
    for t, r in ((0.0, r0), (0.5, (r0 + r1) / 2 * bulge), (1.0, r1)):
        c = p0.lerp(p1, t)
        rings.append([bm.verts.new(c + (u * math.cos(k * 2 * math.pi / sides) + w * math.sin(k * 2 * math.pi / sides)) * r)
                      for k in range(sides)])
    for a, b in ((rings[0], rings[1]), (rings[1], rings[2])):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[2])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def shard(bm, base, direction, h, r):
    d = Vector(direction).normalized()
    up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((1, 0, 0))
    u = d.cross(up).normalized()
    v = d.cross(u).normalized()
    ring0 = [bm.verts.new(Vector(base) + (u * math.cos(k * math.pi / 3) + v * math.sin(k * math.pi / 3)) * r - d * 0.15)
             for k in range(6)]
    ring1 = [bm.verts.new(Vector(base) + d * h * 0.65 + (u * math.cos(k * math.pi / 3) + v * math.sin(k * math.pi / 3)) * r)
             for k in range(6)]
    tip = bm.verts.new(Vector(base) + d * h)
    for k in range(6):
        bm.faces.new((ring0[k], ring0[(k + 1) % 6], ring1[(k + 1) % 6], ring1[k]))
        bm.faces.new((ring1[k], ring1[(k + 1) % 6], tip))
    bm.faces.new(list(reversed(ring0)))


# ---------- pontos do esqueleto ----------
P = {
    "root": Vector((0, 0, 0)),
    "hips": Vector((0, 0, 4.3)),
    "spine": Vector((0, 0.1, 5.3)),
    "chest": Vector((0, 0.25, 6.5)),
    "neck": Vector((0, 0.35, 7.35)),
    "headtop": Vector((0, 0.55, 8.95)),
}
SIDE = {}
for s, side in ((1, "R"), (-1, "L")):
    SIDE[side] = dict(
        s=s,
        shoulder=Vector((s * 0.95, 0.25, 7.05)),
        elbow=Vector((s * 1.3, 0.35, 5.05)),
        wrist=Vector((s * 1.4, 0.55, 3.15)),
        tip=Vector((s * 1.45, 0.8, 2.15)),
        hip=Vector((s * 0.42, 0.0, 4.2)),
        knee=Vector((s * 0.52, 0.22, 2.2)),
        ankle=Vector((s * 0.58, -0.05, 0.28)),
        toe=Vector((s * 0.6, 0.55, 0.0)),
    )

# ---------- malha ----------
part("Pelvis", blob(P["hips"] + Vector((0, 0, 0.1)), 0.55, 0.36, 0.36), MAT_PELE, "Hips")
part("Abdomen", limb(P["hips"] + Vector((0, 0.03, 0.2)), P["spine"] + Vector((0, 0.05, 0.8)), 0.3, 0.42, sides=8, bulge=0.85),
     MAT_PELE, "Spine")
part("Costelas", blob(P["chest"] + Vector((0, 0.0, 0.1)), 0.78, 0.46, 0.62, segs=12), MAT_PELE, "Chest")
for side, d in SIDE.items():
    part(f"Ombro_{side}", blob(d["shoulder"], 0.3, 0.3, 0.26, segs=8, rings=5), MAT_PELE, "Chest")
part("Pescoco", limb(P["neck"] + Vector((0, -0.05, -0.3)), P["neck"] + Vector((0, 0.05, 0.4)), 0.17, 0.15), MAT_PELE, "Head")
# Cabeça alongada, levemente projetada para frente, com um olho grande no centro
part("Cabeca", blob(Vector((0, 0.6, 8.25)), 0.46, 0.58, 0.72, segs=12, rings=8), MAT_PELE, "Head")
part("Crista", limb(Vector((0, 0.35, 8.6)), Vector((0, -0.25, 9.05)), 0.18, 0.04, sides=5), MAT_PELE, "Head")
eye_bm = bmesh.new()
bmesh.ops.create_icosphere(eye_bm, subdivisions=2, radius=0.27, matrix=Matrix.Translation((0, 1.1, 8.35)))
part("Olho", eye_bm, MAT_OLHO, "Head")

for side, d in SIDE.items():
    s = d["s"]
    part(f"BracoSup_{side}", limb(d["shoulder"], d["elbow"], 0.17, 0.12), MAT_PELE, f"UpperArm_{side}")
    part(f"BracoInf_{side}", limb(d["elbow"], d["wrist"], 0.12, 0.09), MAT_PELE, f"LowerArm_{side}")
    part(f"Mao_{side}", blob(d["wrist"] + Vector((0, 0.05, -0.2)), 0.16, 0.13, 0.22, segs=6, rings=4), MAT_PELE, f"Hand_{side}")
    # três garras longas
    for k, spread in enumerate((-0.25, 0.0, 0.25)):
        base = d["wrist"] + Vector((s * spread * 0.4, 0.08, -0.3))
        tip = d["tip"] + Vector((s * spread, 0.1 * (1 - abs(spread) * 2), 0.1 * abs(spread)))
        part(f"Garra_{side}{k}", limb(base, tip, 0.06, 0.012, sides=4), MAT_PELE, f"Hand_{side}")
    part(f"Coxa_{side}", limb(d["hip"], d["knee"], 0.2, 0.14), MAT_PELE, f"UpperLeg_{side}")
    part(f"Canela_{side}", limb(d["knee"], d["ankle"], 0.14, 0.09), MAT_PELE, f"LowerLeg_{side}")
    part(f"Pe_{side}", limb(d["ankle"] + Vector((0, -0.15, 0.05)), d["toe"], 0.13, 0.04, sides=5), MAT_PELE, f"Foot_{side}")

# Cristais roxos crescendo nas costas e no ombro esquerdo
sh_bm = bmesh.new()
for (x, y, z, h, tx, ty, tz) in ((0.0, -0.2, 6.9, 0.9, 0.0, -0.7, 1.0), (0.35, -0.25, 6.5, 0.6, 0.4, -0.8, 0.6),
                                 (-0.3, -0.2, 6.2, 0.55, -0.4, -0.8, 0.5), (-1.0, 0.15, 7.25, 0.7, -0.4, -0.2, 1.0),
                                 (-0.85, 0.35, 7.2, 0.4, -0.2, 0.3, 1.0)):
    shard(sh_bm, (x, y, z), (tx, ty, tz), h, h * 0.22)
part("CristaisCostas", sh_bm, MAT_CRISTAL, "Chest")


def join(objs, name):
    with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, object=objs[0]):
        bpy.ops.object.join()
    objs[0].name = name
    objs[0].data.name = name
    return objs[0]


groups = {}
for ob, mat in PARTS:
    groups.setdefault(mat.name, []).append(ob)
body_mesh = join(groups["PeleObservador"], "Observador_Corpo")
eye_mesh = groups["OlhoRoxo"][0]
eye_mesh.name = "Observador_Olho"
crys_mesh = groups["CristalRoxo"][0]
crys_mesh.name = "Observador_Cristais"
meshes = [body_mesh, eye_mesh, crys_mesh]

# ---------- armature ----------
arm_data = bpy.data.armatures.new("Observador_Rig")
arm = bpy.data.objects.new("Observador", arm_data)
sc.collection.objects.link(arm)
arm.show_in_front = True
win = bpy.context.window_manager.windows[0]
vl = sc.view_layers[0]
vl.objects.active = arm
arm.select_set(True)
with bpy.context.temp_override(window=win, scene=sc, view_layer=vl, active_object=arm, object=arm, selected_objects=[arm]):
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def bone(name, head, tail, parent=None, connect=False):
        b = eb.new(name)
        b.head = head
        b.tail = tail
        if parent:
            b.parent = eb[parent]
            b.use_connect = connect
        return b

    bone("Root", P["root"], P["root"] + Vector((0, 0.8, 0)))
    bone("Hips", P["hips"], P["spine"], "Root")
    bone("Spine", P["spine"], P["chest"], "Hips", True)
    bone("Chest", P["chest"], P["neck"], "Spine", True)
    bone("Head", P["neck"], P["headtop"], "Chest", True)
    for side, d in SIDE.items():
        bone(f"UpperArm_{side}", d["shoulder"], d["elbow"], "Chest")
        bone(f"LowerArm_{side}", d["elbow"], d["wrist"], f"UpperArm_{side}", True)
        bone(f"Hand_{side}", d["wrist"], d["tip"], f"LowerArm_{side}", True)
        bone(f"UpperLeg_{side}", d["hip"], d["knee"], "Hips")
        bone(f"LowerLeg_{side}", d["knee"], d["ankle"], f"UpperLeg_{side}", True)
        bone(f"Foot_{side}", d["ankle"], d["toe"], f"LowerLeg_{side}", True)
    bpy.ops.object.mode_set(mode="OBJECT")

for m in meshes:
    m.parent = arm
    mod = m.modifiers.new("Armature", "ARMATURE")
    mod.object = arm

# ---------- animação ----------
REST = {b.name: b.matrix_local.to_quaternion() for b in arm_data.bones}
for pb in arm.pose.bones:
    pb.rotation_mode = "QUATERNION"

X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def rot(bone, *deltas):
    """Rotações no espaço do armature em repouso (eixo, ângulo) -> quaternion local do osso."""
    q = Quaternion()
    for axis, ang in deltas:
        q = Quaternion(Vector(axis), ang) @ q
    R = REST[bone]
    return R.inverted() @ q @ R


def loc(bone, world_delta):
    return REST[bone].inverted() @ Vector(world_delta)


def key_pose(frame, pose):
    for pb in arm.pose.bones:
        q, l = pose.get(pb.name, (None, None))
        pb.rotation_quaternion = q if q is not None else Quaternion()
        pb.location = l if l is not None else Vector()
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        pb.keyframe_insert("location", frame=frame)


def new_action(name):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = act
    return act


# Convenções (eixo X do armature): +ângulo leva perna/braço pendurado para a FRENTE;
# no tronco, +ângulo inclina para TRÁS. Braço para fora: eixo Y com -s*ângulo.

# Parado: respiração lenta, cabeça inclinando como quem observa; 60 quadros, loop
new_action("Parado")
N = 60
for f in range(N + 1):
    t = 2 * math.pi * f / N
    pose = {
        "Spine": (rot("Spine", (X, 0.03 * math.sin(t))), None),
        "Chest": (rot("Chest", (X, 0.05 * math.sin(t))), None),
        "Head": (rot("Head", (Y, 0.18 * math.sin(t)), (Z, 0.15 * math.sin(t * 0.5 * 2)), (X, -0.05)), None),
        "Hips": (None, loc("Hips", (0, 0, -0.03 + 0.03 * math.sin(t)))),
    }
    for side, d in SIDE.items():
        s = d["s"]
        sway = 0.06 * math.sin(t + (0 if s > 0 else 1.2))
        pose[f"UpperArm_{side}"] = (rot(f"UpperArm_{side}", (X, sway), (Y, -s * 0.05)), None)
        pose[f"LowerArm_{side}"] = (rot(f"LowerArm_{side}", (X, 0.08 + 0.04 * math.sin(t + 0.6))), None)
        pose[f"Hand_{side}"] = (rot(f"Hand_{side}", (X, 0.1 + 0.08 * math.sin(t + 1.1))), None)
    key_pose(f + 1, pose)

# Andar: passos longos e lentos, braços balançando ao contrário das pernas; 40 quadros, loop
new_action("Andar")
N = 40
for f in range(N + 1):
    t = 2 * math.pi * f / N
    pose = {
        "Hips": (rot("Hips", (Z, 0.08 * math.sin(t))), loc("Hips", (0, 0, -0.18 * abs(math.sin(t))))),
        "Spine": (rot("Spine", (Z, -0.06 * math.sin(t)), (X, -0.06)), None),
        "Chest": (rot("Chest", (Z, -0.05 * math.sin(t))), None),
        "Head": (rot("Head", (Z, 0.08 * math.sin(t)), (X, 0.05)), None),
    }
    for side, d in SIDE.items():
        s = d["s"]
        ph = t + (0 if s > 0 else math.pi)
        swing = 0.42 * math.sin(ph)
        knee = -0.7 * max(0.0, math.cos(ph))  # dobra o joelho enquanto a perna vai à frente
        pose[f"UpperLeg_{side}"] = (rot(f"UpperLeg_{side}", (X, swing)), None)
        pose[f"LowerLeg_{side}"] = (rot(f"LowerLeg_{side}", (X, knee)), None)
        pose[f"Foot_{side}"] = (rot(f"Foot_{side}", (X, -0.25 * swing)), None)
        pose[f"UpperArm_{side}"] = (rot(f"UpperArm_{side}", (X, -0.3 * math.sin(ph)), (Y, -s * 0.06)), None)
        pose[f"LowerArm_{side}"] = (rot(f"LowerArm_{side}", (X, 0.15 + 0.12 * max(0.0, -math.sin(ph)))), None)
        pose[f"Hand_{side}"] = (rot(f"Hand_{side}", (X, 0.12)), None)
    key_pose(f + 1, pose)

# Atacar: ergue os dois braços, inclina para trás e golpeia para baixo com as garras; 36 quadros
new_action("Atacar")


def attack_pose(wind, strike):
    pose = {
        "Hips": (None, loc("Hips", (0, 0.6 * strike, -0.35 * strike))),
        "Spine": (rot("Spine", (X, 0.12 * wind - 0.25 * strike)), None),
        "Chest": (rot("Chest", (X, 0.15 * wind - 0.3 * strike)), None),
        "Head": (rot("Head", (X, 0.2 * wind + 0.25 * strike)), None),
        "UpperLeg_R": (rot("UpperLeg_R", (X, 0.45 * strike)), None),
        "LowerLeg_R": (rot("LowerLeg_R", (X, -0.35 * strike)), None),
        "UpperLeg_L": (rot("UpperLeg_L", (X, -0.25 * strike + 0.05 * wind)), None),
        "LowerLeg_L": (rot("LowerLeg_L", (X, -0.25 * strike)), None),
    }
    for side, d in SIDE.items():
        s = d["s"]
        pose[f"UpperArm_{side}"] = (rot(f"UpperArm_{side}", (X, 2.7 * wind + 1.0 * strike), (Y, -s * (0.35 * wind + 0.1 * strike))), None)
        pose[f"LowerArm_{side}"] = (rot(f"LowerArm_{side}", (X, 0.5 * wind + 0.1 * strike)), None)
        pose[f"Hand_{side}"] = (rot(f"Hand_{side}", (X, -0.3 * wind + 0.35 * strike)), None)
    return pose


for f, wind, strike in ((1, 0, 0), (10, 0.9, 0), (14, 1.0, 0), (18, 0, 1.0), (24, 0, 1.0), (36, 0, 0)):
    key_pose(f, attack_pose(wind, strike))

arm.animation_data.action = bpy.data.actions["Parado"]
sc.frame_start, sc.frame_end = 1, 61
sc.frame_set(1)

print("tris corpo", tri_count(body_mesh), "olho", tri_count(eye_mesh), "cristais", tri_count(crys_mesh))
print("total", sum(tri_count(m) for m in meshes))
bb = [m.matrix_world @ Vector(c) for m in meshes for c in m.bound_box]
print("bbox", [round(max(v[i] for v in bb) - min(v[i] for v in bb), 2) for i in range(3)])
print("bones", len(arm_data.bones), [a.name for a in bpy.data.actions])


def finalize():
    arm.animation_data.action = bpy.data.actions["Parado"]
    sc.frame_set(1)
    setup_preview(9.0, (0, 0, 4.6), dist_mult=1.9, view_dir=(0.7, 1.0, 0.25))
    render_to(f"{SHOT_DIR}/Observador.png")
    for act, frame in (("Parado", 15), ("Andar", 10), ("Atacar", 14), ("Atacar", 20)):
        arm.animation_data.action = bpy.data.actions[act]
        sc.frame_set(frame)
        render_to(f"{SHOT_DIR}/Observador_{act}_{frame}.png")
    arm.animation_data.action = bpy.data.actions["Parado"]
    sc.frame_set(1)
    save_blend("Observador")
    objs = [arm] + meshes
    export_fbx("Observador", objs, animations=True, all_actions=True)
    for act in ("Parado", "Andar", "Atacar"):
        a = bpy.data.actions[act]
        arm.animation_data.action = a
        sc.frame_start, sc.frame_end = int(a.frame_range[0]), int(a.frame_range[1])
        export_fbx(f"anim/Observador_{act}", objs, animations=True, all_actions=False)
    arm.animation_data.action = bpy.data.actions["Parado"]
    sc.frame_start, sc.frame_end = 1, 61
    sc.frame_set(1)
    save_blend("Observador")
    print("finalizado")


if globals().get("FINALIZE", False):
    finalize()
