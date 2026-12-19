# Gera os 5 clusters de cristal (3 comuns ciano, 2 raros roxos) em studs.
# Rodar no Blender: exec(open(".../assets/blender/scripts/cristais.py").read())
import random

exec(open("C:/Users/raaul/OneDrive/Documentos/UltimaExpedicao/assets/blender/scripts/common.py").read())


def add_crystal(bm, base, direction, height, radius, rng):
    """Prisma hexagonal facetado com ponta piramidal (34 tris)."""
    d = Vector(direction).normalized()
    # base ortonormal
    up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((1, 0, 0))
    u = d.cross(up).normalized()
    v = d.cross(u).normalized()
    twist = rng.uniform(0, math.pi / 3)
    body = height * rng.uniform(0.62, 0.72)
    rings = []
    # anel enterrado (um pouco abaixo da base), anel do meio levemente mais largo, anel do topo
    for t, rmul in ((-0.25 * radius, 0.85), (body * 0.45, 1.06), (body, 1.0)):
        ring = []
        for k in range(6):
            a = twist + k * math.pi / 3
            r = radius * rmul * rng.uniform(0.93, 1.07)
            p = Vector(base) + d * t + (u * math.cos(a) + v * math.sin(a)) * r
            ring.append(bm.verts.new(p))
        rings.append(ring)
    tip = bm.verts.new(Vector(base) + d * height + u * rng.uniform(-0.08, 0.08) * radius)
    for a, b in ((rings[0], rings[1]), (rings[1], rings[2])):
        for k in range(6):
            bm.faces.new((a[k], a[(k + 1) % 6], b[(k + 1) % 6], b[k]))
    for k in range(6):
        bm.faces.new((rings[2][k], rings[2][(k + 1) % 6], tip))
    bm.faces.new(list(reversed(rings[0])))


def add_rock(bm, center, sx, sy, sz, rng, subdiv=1):
    """Rocha low-poly: icosfera achatada com vértices deslocados."""
    tmp = bmesh.new()
    bmesh.ops.create_icosphere(tmp, subdivisions=subdiv, radius=1.0)
    for vert in tmp.verts:
        j = 1.0 + rng.uniform(-0.18, 0.18)
        vert.co = Vector((vert.co.x * sx * j, vert.co.y * sy * j, max(vert.co.z, -0.35) * sz * j))
        vert.co += Vector(center)
    me = bpy.data.meshes.new("_tmp")
    tmp.to_mesh(me)
    tmp.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def build_cluster(name, seed, n_crystals, height, crystal_mat, rock_mat, accent=None, offset=(0, 0, 0),
                  base_size=None, small_cyan=0):
    rng = random.Random(seed)
    if base_size is None:
        base_size = (height * 0.36, height * 0.3, height * 0.13)
    root = empty(name, 1.5)
    root.location = offset
    # rocha da base (1 ou 2 blocos)
    rbm = bmesh.new()
    bx, by, bz = base_size
    add_rock(rbm, (0, 0, bz * 0.3), bx, by, bz, rng)
    add_rock(rbm, (bx * 0.55, -by * 0.35, bz * 0.15), bx * 0.45, by * 0.45, bz * 0.6, rng)
    bmesh.ops.remove_doubles(rbm, verts=rbm.verts, dist=0.001)
    # assenta a rocha em z=0
    zmin = min(vv.co.z for vv in rbm.verts)
    for vv in rbm.verts:
        vv.co.z -= zmin
    rock_top = bz * 0.9
    mesh_object(name + "_Rocha", rbm, rock_mat, root)

    cbm = bmesh.new()
    # cristal principal (define a altura do cluster)
    main_r = height * 0.11
    add_crystal(cbm, (0, 0, rock_top * 0.6), (rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 1),
                height - rock_top * 0.6, main_r, rng)
    for i in range(n_crystals - 1):
        ang = i / (n_crystals - 1) * 2 * math.pi + rng.uniform(-0.3, 0.3)
        dist = rng.uniform(0.3, 0.7) * min(bx, by)
        base = (math.cos(ang) * dist, math.sin(ang) * dist, rock_top * rng.uniform(0.35, 0.7))
        tilt = rng.uniform(0.25, 0.75)
        direction = (math.cos(ang) * tilt, math.sin(ang) * tilt, 1)
        h = height * rng.uniform(0.35, 0.72)
        add_crystal(cbm, base, direction, h, h * rng.uniform(0.12, 0.16), rng)
    mesh_object(name + "_Cristal", cbm, crystal_mat, root)

    extra = []
    if small_cyan:
        sbm = bmesh.new()
        for i in range(small_cyan):
            ang = rng.uniform(0, 2 * math.pi)
            dist = rng.uniform(0.7, 1.0) * bx
            base = (math.cos(ang) * dist, math.sin(ang) * dist, 0.25)
            h = rng.uniform(1.2, 2.0)
            add_crystal(sbm, base, (math.cos(ang) * 0.6, math.sin(ang) * 0.6, 1), h, h * 0.15, rng)
        extra.append(mesh_object(name + "_CristalCiano", sbm, MAT_CIANO, root))

    if accent:
        # Marcador da Fundação: estaca de metal âmbar cravada na rocha, com anel
        abm = bmesh.new()
        sx, sy = bx * 0.5, -by * 0.75
        bmesh.ops.create_cone(abm, cap_ends=True, segments=6, radius1=0.22, radius2=0.18, depth=2.6,
                              matrix=__import__("mathutils").Matrix.Translation((sx, sy, 1.3)))
        bmesh.ops.create_cone(abm, cap_ends=True, segments=6, radius1=0.32, radius2=0.32, depth=0.22,
                              matrix=__import__("mathutils").Matrix.Translation((sx, sy, 2.3)))
        bmesh.ops.create_cube(abm, size=1.0, matrix=__import__("mathutils").Matrix.LocRotScale(
            Vector((sx, sy + 0.0, 2.75)), None, Vector((0.7, 0.08, 0.4))))
        extra.append(mesh_object(name + "_MetalFundacao", abm, accent, root))
    return root


reset_scene()
MAT_ROCHA = material("Rocha", PALETTE["Rocha"], roughness=0.9)
MAT_CIANO = material("CristalCiano", PALETTE["CristalCiano"], emission=0.5, roughness=0.25)
MAT_ROXO = material("CristalRoxo", PALETTE["CristalRoxo"], emission=0.6, roughness=0.2)
MAT_METAL = material("MetalFundacao", PALETTE["MetalFundacao"], roughness=0.45, metallic=0.25)

CLUSTERS = [
    # nome, seed, pontas, altura, material, extra
    ("Cristal_Comum_A", 11, 5, 6.0, MAT_CIANO, dict()),
    ("Cristal_Comum_B", 23, 7, 7.5, MAT_CIANO, dict()),
    ("Cristal_Comum_C", 37, 9, 9.0, MAT_CIANO, dict()),
    ("Cristal_Raro_A", 51, 7, 10.0, MAT_ROXO, dict(small_cyan=3)),
    ("Cristal_Raro_B", 67, 9, 11.0, MAT_ROXO, dict(accent=MAT_METAL)),
]
roots = []
for i, (nm, seed, n, h, mat, kw) in enumerate(CLUSTERS):
    roots.append(build_cluster(nm, seed, n, h, mat, MAT_ROCHA, offset=(i * 9.0, 0, 0), **kw))

for r in roots:
    tris = sum(tri_count(c) for c in r.children)
    hz = max((c.matrix_world @ Vector(b)).z for c in r.children for b in c.bound_box)
    print(r.name, "tris:", tris, "altura:", round(hz, 2))

# --- renders, .blend e FBX ---
def _family(r):
    return [r] + list(r.children_recursive)


for r in roots:
    for o in roots:
        for c in _family(o):
            c.hide_render = o is not r
    hz = max((c.matrix_world @ Vector(b)).z for c in r.children for b in c.bound_box)
    setup_preview(hz, (r.location.x, r.location.y, hz * 0.42), dist_mult=1.7)
    render_to(f"{SHOT_DIR}/{r.name}.png")
for o in roots:
    for c in _family(o):
        c.hide_render = False
setup_preview(11, (18, 0, 4.5), dist_mult=6.0, view_dir=(0.0, -1.0, 0.3))
render_to(f"{SHOT_DIR}/Cristais_todos.png")

save_blend("Cristais")
# FBX: um arquivo por cluster, com o cluster na origem
for r in roots:
    old = r.location.copy()
    r.location = (0, 0, 0)
    bpy.context.view_layer.update()
    export_fbx(r.name, _family(r))
    r.location = old
bpy.context.view_layer.update()
save_blend("Cristais")
print("exportado")
