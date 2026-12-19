# Rastejante: criatura de 6 patas, corpo achatado segmentado, olhos laranja emissivos.
# Em studs, olhando para +Y no Blender (vira -Z / LookVector no Roblox).
# Armature: Root > Body > Head + 6 patas (Upper/Lower). Ações: Andar (loop), Atacar, Recuar (loop).
import random
from mathutils import Matrix, Quaternion

exec(open("C:/Users/raaul/OneDrive/Documentos/UltimaExpedicao/assets/blender/scripts/common.py").read())

rng = random.Random(7)
reset_scene()
sc = bpy.context.scene
sc.render.fps = 30

MAT_CARAPACA = material("Carapaca", PALETTE["Carapaca"], roughness=0.55)
MAT_OLHO = material("OlhoLaranja", PALETTE["OlhoLaranja"], emission=4.0, roughness=0.3)
MAT_CRISTAL = material("CristalCiano", PALETTE["CristalCiano"], emission=0.6, roughness=0.25)

BODY_Z = 1.3
PARTS = []  # (objeto, material)


def part(name, bm, mat, group):
    ob = mesh_object(name, bm, mat)
    vg = ob.vertex_groups.new(name=group)
    vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    PARTS.append((ob, mat))
    return ob


def blob(center, sx, sy, sz, segs=8, rings=4, jitter=0.06):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    for v in bm.verts:
        j = 1 + rng.uniform(-jitter, jitter)
        v.co = Vector((v.co.x * sx * j, v.co.y * sy * j, v.co.z * sz * j)) + Vector(center)
    return bm


def limb(p0, p1, r0, r1, sides=5):
    """Prisma afunilado de p0 a p1 (ponta fechada)."""
    bm = bmesh.new()
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0).normalized()
    up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
    u = d.cross(up).normalized()
    w = d.cross(u).normalized()
    a_ring, b_ring = [], []
    for k in range(sides):
        a = k * 2 * math.pi / sides
        off = u * math.cos(a) + w * math.sin(a)
        a_ring.append(bm.verts.new(p0 + off * r0))
        b_ring.append(bm.verts.new(p1 + off * r1))
    for k in range(sides):
        bm.faces.new((a_ring[k], a_ring[(k + 1) % sides], b_ring[(k + 1) % sides], b_ring[k]))
    bm.faces.new(list(reversed(a_ring)))
    bm.faces.new(b_ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def shard(bm, base, direction, h, r):
    d = Vector(direction).normalized()
    up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((1, 0, 0))
    u = d.cross(up).normalized()
    v = d.cross(u).normalized()
    ring0 = [bm.verts.new(Vector(base) + (u * math.cos(k * math.pi / 3) + v * math.sin(k * math.pi / 3)) * r - d * 0.2)
             for k in range(6)]
    ring1 = [bm.verts.new(Vector(base) + d * h * 0.65 + (u * math.cos(k * math.pi / 3) + v * math.sin(k * math.pi / 3)) * r)
             for k in range(6)]
    tip = bm.verts.new(Vector(base) + d * h)
    for k in range(6):
        bm.faces.new((ring0[k], ring0[(k + 1) % 6], ring1[(k + 1) % 6], ring1[k]))
        bm.faces.new((ring1[k], ring1[(k + 1) % 6], tip))
    bm.faces.new(list(reversed(ring0)))


# ---------- malha ----------
# Abdômen: 4 placas sobrepostas (de trás para frente), afinando para trás
for i, (y, sx, sz) in enumerate(((-1.95, 0.95, 0.42), (-1.45, 1.25, 0.52), (-0.9, 1.45, 0.58), (-0.35, 1.5, 0.6))):
    part(f"Abdomen_{i}", blob((0, y, BODY_Z + 0.02 * i), sx, 0.42, sz, segs=10, rings=4), MAT_CARAPACA, "Body")
# Tórax
part("Torax", blob((0, 0.35, BODY_Z + 0.05), 1.35, 0.62, 0.55, segs=10, rings=5), MAT_CARAPACA, "Body")
# Cabeça (achatada, larga na frente)
part("Cabeca", blob((0, 1.45, BODY_Z - 0.05), 1.05, 0.65, 0.45, segs=10, rings=5), MAT_CARAPACA, "Head")
# Mandíbulas
for s in (-1, 1):
    part(f"Mandibula_{s}", limb((s * 0.45, 1.85, BODY_Z - 0.2), (s * 0.18, 2.3, BODY_Z - 0.3), 0.14, 0.03, sides=4),
         MAT_CARAPACA, "Head")
# Olhos: 2 grandes + 2 pequenos
eye_bm = bmesh.new()
for (x, y, z, r) in ((0.42, 1.92, BODY_Z + 0.12, 0.17), (-0.42, 1.92, BODY_Z + 0.12, 0.17),
                     (0.7, 1.7, BODY_Z + 0.18, 0.1), (-0.7, 1.7, BODY_Z + 0.18, 0.1)):
    bmesh.ops.create_icosphere(eye_bm, subdivisions=1, radius=r, matrix=Matrix.Translation((x, y, z)))
part("Olhos", eye_bm, MAT_OLHO, "Head")
# Cristais nas costas (Floresta Mineral)
sh_bm = bmesh.new()
for (x, y, h, tx, ty) in ((0.0, -0.9, 0.9, 0.0, -0.3), (0.45, -1.4, 0.6, 0.35, -0.3), (-0.4, -0.5, 0.65, -0.35, 0.0),
                          (0.3, 0.2, 0.45, 0.3, 0.2)):
    shard(sh_bm, (x, y, BODY_Z + 0.45), (tx, ty, 1), h, h * 0.2)
part("CristaisCostas", sh_bm, MAT_CRISTAL, "Body")

# Patas: (lado, y do quadril, abertura para frente/trás)
LEGS = []
for s, side in ((1, "R"), (-1, "L")):
    for idx, (hy, fwd) in enumerate(((0.75, 0.9), (0.25, 0.0), (-0.35, -0.9)), start=1):
        hip = Vector((s * 1.05, hy, BODY_Z))
        knee = Vector((s * 2.15, hy + fwd * 0.55, BODY_Z + 0.85))
        foot = Vector((s * 2.85, hy + fwd * 1.0, 0.0))
        name = f"Leg_{side}{idx}"
        part(name + "_Upper", limb(hip, knee, 0.26, 0.19), MAT_CARAPACA, name + "_Upper")
        part(name + "_Lower", limb(knee, foot, 0.19, 0.05), MAT_CARAPACA, name + "_Lower")
        LEGS.append((name, s, idx, hip, knee, foot))


def join(objs, name):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, object=objs[0]):
        bpy.ops.object.join()
    objs[0].name = name
    objs[0].data.name = name
    return objs[0]


groups = {}
for ob, mat in PARTS:
    groups.setdefault(mat.name, []).append(ob)
body_mesh = join(groups["Carapaca"], "Rastejante_Corpo")
eye_mesh = join(groups["OlhoLaranja"], "Rastejante_Olhos")
crys_mesh = join(groups["CristalCiano"], "Rastejante_Cristais")
meshes = [body_mesh, eye_mesh, crys_mesh]

# ---------- armature ----------
arm_data = bpy.data.armatures.new("Rastejante_Rig")
arm = bpy.data.objects.new("Rastejante", arm_data)
sc.collection.objects.link(arm)
arm.show_in_front = True
win = bpy.context.window_manager.windows[0]
vl = sc.view_layers[0]
vl.objects.active = arm
arm.select_set(True)
with bpy.context.temp_override(window=win, scene=sc, view_layer=vl, active_object=arm, object=arm, selected_objects=[arm]):
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    root = eb.new("Root"); root.head = (0, 0, 0); root.tail = (0, 0.8, 0)
    body = eb.new("Body"); body.head = (0, -0.6, BODY_Z); body.tail = (0, 0.9, BODY_Z); body.parent = root
    head = eb.new("Head"); head.head = (0, 0.9, BODY_Z); head.tail = (0, 2.2, BODY_Z); head.parent = body
    head.use_connect = False
    for (name, s, idx, hip, knee, foot) in LEGS:
        up = eb.new(name + "_Upper"); up.head = hip; up.tail = knee; up.parent = body
        lo = eb.new(name + "_Lower"); lo.head = knee; lo.tail = foot; lo.parent = up; lo.use_connect = True
    bpy.ops.object.mode_set(mode="OBJECT")

for m in meshes:
    m.parent = arm
    mod = m.modifiers.new("Armature", "ARMATURE")
    mod.object = arm

# ---------- animação ----------
REST = {b.name: b.matrix_local.to_quaternion() for b in arm_data.bones}
for pb in arm.pose.bones:
    pb.rotation_mode = "QUATERNION"


def rot(bone, *deltas):
    """Rotações dadas no espaço do armature (eixo, ângulo) -> quaternion local do osso."""
    q = Quaternion()
    for axis, ang in deltas:
        q = Quaternion(Vector(axis), ang) @ q
    R = REST[bone]
    return R.inverted() @ q @ R


def loc(bone, world_delta):
    return REST[bone].inverted() @ Vector(world_delta)


def key_pose(frame, pose):
    """pose: {bone: (quat ou None, loc ou None)}"""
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


GROUP_A = {("L", 1), ("R", 2), ("L", 3)}


def gait_pose(t, swing=0.38, lift=0.45, direction=1.0, body_drop=0.0, head_pitch=0.0, bob=0.06):
    pose = {}
    for (name, s, idx, hip, knee, foot) in LEGS:
        side = "R" if s > 0 else "L"
        ph = 2 * math.pi * t + (0 if (side, idx) in GROUP_A else math.pi)
        sw = swing * math.sin(ph) * direction
        lf = lift * max(0.0, math.cos(ph) * direction)
        crouch = body_drop / 1.75  # compensa o corpo abaixado para os pés ficarem no chão
        pose[name + "_Upper"] = (rot(name + "_Upper", ((0, 0, 1), s * sw), ((0, 1, 0), -s * (lf + crouch))), None)
        pose[name + "_Lower"] = (rot(name + "_Lower", ((0, 1, 0), s * lf * 0.6)), None)
    b = bob * math.sin(4 * math.pi * t)
    pose["Body"] = (rot("Body", ((0, 0, 1), 0.05 * math.sin(2 * math.pi * t))), loc("Body", (0, 0, b - body_drop)))
    pose["Head"] = (rot("Head", ((1, 0, 0), head_pitch + 0.05 * math.sin(2 * math.pi * t))), None)
    return pose


# Andar: 30 quadros (1 s), loop
new_action("Andar")
N = 30
for f in range(N + 1):
    key_pose(f + 1, gait_pose(f / N))

# Recuar: corre para trás, corpo baixo e cabeça encolhida; 16 quadros, loop
new_action("Recuar")
N = 16
for f in range(N + 1):
    key_pose(f + 1, gait_pose(f / N, swing=0.45, lift=0.5, direction=-1.0, body_drop=0.25, head_pitch=0.25, bob=0.04))

# Atacar: empina, dá o bote para frente e volta; 30 quadros
new_action("Atacar")


def attack_pose(rear, lunge):
    pose = {}
    pitch = -0.55 * rear + 0.12 * lunge  # rotação em X: negativo levanta a frente
    pose["Body"] = (rot("Body", ((1, 0, 0), -pitch)), loc("Body", (0, 0.9 * lunge, 0.35 * rear - 0.05 * lunge)))
    pose["Head"] = (rot("Head", ((1, 0, 0), 0.3 * rear - 0.2 * lunge)), None)
    for (name, s, idx, hip, knee, foot) in LEGS:
        if idx == 1:  # patas da frente sobem e golpeiam
            raise_up = 0.9 * rear + 0.3 * lunge
            pose[name + "_Upper"] = (rot(name + "_Upper", ((0, 1, 0), -s * raise_up), ((0, 0, 1), s * 0.5 * rear)), None)
            pose[name + "_Lower"] = (rot(name + "_Lower", ((0, 1, 0), s * 0.7 * rear)), None)
        elif idx == 2:
            pose[name + "_Upper"] = (rot(name + "_Upper", ((0, 1, 0), -s * (0.12 * lunge - 0.35 * rear))), None)
        elif idx == 3:  # traseiras firmam
            pose[name + "_Upper"] = (rot(name + "_Upper", ((0, 1, 0), s * 0.15 * rear)), None)
    return pose


for f, rear, lunge in ((1, 0, 0), (9, 1.0, 0.0), (12, 1.05, 0.0), (16, 0.0, 1.0), (20, 0.0, 1.0), (30, 0, 0)):
    key_pose(f, attack_pose(rear, lunge))

for act in bpy.data.actions:
    for fc in getattr(act, "fcurves", []):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"

arm.animation_data.action = bpy.data.actions["Andar"]
sc.frame_start, sc.frame_end = 1, 31
sc.frame_set(1)

print("tris corpo", tri_count(body_mesh), "olhos", tri_count(eye_mesh), "cristais", tri_count(crys_mesh))
print("total", sum(tri_count(m) for m in meshes))
bb = [m.matrix_world @ Vector(c) for m in meshes for c in m.bound_box]
print("bbox", [round(max(v[i] for v in bb) - min(v[i] for v in bb), 2) for i in range(3)])
print("bones", len(arm_data.bones), [a.name for a in bpy.data.actions])

# ---------- renders, .blend e FBX ----------
def finalize():
    preview_targets = meshes
    # render principal (pose de descanso, quadro 1 de Andar)
    arm.animation_data.action = bpy.data.actions["Andar"]
    sc.frame_set(1)
    setup_preview(2.6, (0, 0, 1.0), dist_mult=3.2, view_dir=(0.85, 1.0, 0.55))
    render_to(f"{SHOT_DIR}/Rastejante.png")
    for act, frame in (("Andar", 8), ("Atacar", 12), ("Recuar", 5)):
        arm.animation_data.action = bpy.data.actions[act]
        sc.frame_set(frame)
        render_to(f"{SHOT_DIR}/Rastejante_{act}.png")
    arm.animation_data.action = bpy.data.actions["Andar"]
    sc.frame_set(1)
    save_blend("Rastejante")
    objs = [arm] + meshes
    sc.frame_start, sc.frame_end = 1, 31
    export_fbx("Rastejante", objs, animations=True, all_actions=True)
    for act in ("Andar", "Atacar", "Recuar"):
        a = bpy.data.actions[act]
        arm.animation_data.action = a
        sc.frame_start, sc.frame_end = int(a.frame_range[0]), int(a.frame_range[1])
        export_fbx(f"anim/Rastejante_{act}", objs, animations=True, all_actions=False)
    arm.animation_data.action = bpy.data.actions["Andar"]
    sc.frame_start, sc.frame_end = 1, 31
    sc.frame_set(1)
    save_blend("Rastejante")
    print("finalizado")


finalize()
