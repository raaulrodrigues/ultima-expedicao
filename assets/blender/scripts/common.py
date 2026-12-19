# Utilidades compartilhadas pelos scripts de modelos (rodar dentro do Blender).
# Escala: 1 unidade do Blender = 1 stud do Roblox. No Import 3D do Studio, use a unidade "Stud".
import bpy
import bmesh
import math
from mathutils import Vector

REPO = "C:/Users/raaul/OneDrive/Documentos/UltimaExpedicao"
BLEND_DIR = REPO + "/assets/blender"
FBX_DIR = REPO + "/assets/fbx"
SHOT_DIR = REPO + "/docs/screenshots/modelos"

# Paleta "Floresta Mineral"
PALETTE = {
    "Rocha": "#4E5D70",
    "RochaEscura": "#36414F",
    "CristalCiano": "#3FE0D0",
    "CristalRoxo": "#A45CFF",
    "Fungo": "#7BE36A",
    "MetalFundacao": "#FFB347",
    "OlhoLaranja": "#FF6A3D",
    "Carapaca": "#3A4656",
    "CarapacaClara": "#5B6B7E",
    "PeleObservador": "#2B2F3A",
}


def hex_to_linear(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (out[0], out[1], out[2], 1.0)


def reset_scene():
    bpy.ops.wm.read_homefile(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "NONE"
    return sc


def material(name, hexcolor, emission=0.0, roughness=0.6, metallic=0.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    col = hex_to_linear(hexcolor)
    bsdf.inputs["Base Color"].default_value = col
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission > 0:
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = emission
    mat.diffuse_color = col
    return mat


def mesh_object(name, bm, mat=None, parent=None):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = False
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if mat:
        me.materials.append(mat)
    if parent:
        ob.parent = parent
    return ob


def empty(name, size=1.0):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = size
    bpy.context.scene.collection.objects.link(e)
    return e


def tri_count(ob):
    me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    n = sum(len(p.vertices) - 2 for p in me.polygons)
    return n


def setup_preview(target_height, target_center=(0, 0, 0), dist_mult=2.2, bg="#1A2230", view_dir=(0.75, -1.0, 0.45)):
    """Câmera, luzes e mundo para um render rápido em EEVEE."""
    sc = bpy.context.scene
    world = bpy.data.worlds.get("Preview") or bpy.data.worlds.new("Preview")
    world.use_nodes = True
    bg_node = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg_node.inputs["Color"].default_value = hex_to_linear(bg)
    bg_node.inputs["Strength"].default_value = 1.0
    sc.world = world
    for ob in [o for o in sc.objects if o.name.startswith("Preview_")]:
        bpy.data.objects.remove(ob, do_unlink=True)
    c = Vector(target_center)
    d = target_height * dist_mult
    cam_data = bpy.data.cameras.new("Preview_Cam")
    cam_data.lens = 50
    cam = bpy.data.objects.new("Preview_Cam", cam_data)
    sc.collection.objects.link(cam)
    cam.location = c + Vector(view_dir) * d
    direction = c - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    for nm, loc, energy, col in (
        ("Preview_Key", (d, -d, d * 1.2), 3.0, "#FFF2E0"),
        ("Preview_Rim", (-d, d, d * 0.8), 2.0, "#7FB8FF"),
    ):
        ld = bpy.data.lights.new(nm, "SUN")
        ld.energy = energy
        ld.color = hex_to_linear(col)[:3]
        lo = bpy.data.objects.new(nm, ld)
        sc.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (c - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    try:
        sc.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 960
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        pass
    return cam


def render_to(path):
    sc = bpy.context.scene
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def save_blend(name):
    bpy.ops.wm.save_as_mainfile(filepath=f"{BLEND_DIR}/{name}.blend", compress=True)


def export_fbx(name, objects=None, animations=False, all_actions=True):
    objs = objects or [o for o in bpy.context.scene.objects if not o.name.startswith("Preview_")]
    win = bpy.context.window_manager.windows[0]
    with bpy.context.temp_override(window=win, scene=bpy.context.scene,
                                   view_layer=bpy.context.scene.view_layers[0],
                                   selected_objects=objs, active_object=objs[0]):
        _do_export_fbx(name, animations, all_actions)


def _do_export_fbx(name, animations, all_actions=True):
    bpy.ops.export_scene.fbx(
        filepath=f"{FBX_DIR}/{name}.fbx",
        use_selection=True,
        object_types={"EMPTY", "MESH", "ARMATURE"},
        global_scale=0.01,  # o FBX sai em cm (x100); 0.01 deixa os valores crus = studs, que é o que o Import 3D usa
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        axis_forward="-Z",
        axis_up="Y",
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        add_leaf_bones=False,
        bake_anim=animations,
        bake_anim_use_all_actions=animations and all_actions,
        bake_anim_use_nla_strips=False,
        bake_anim_force_startend_keying=True,
        bake_anim_simplify_factor=0.0,
    )
