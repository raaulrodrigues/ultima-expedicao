# Texturas PBR (bake de material procedural) para os modelos da Última Expedição.
# Uso no Blender, com o .blend do modelo aberto:
#   MODEL = "Rastejante"; exec(open(".../assets/blender/scripts/texturas.py").read())
# Gera assets/textures/<Modelo>/<Objeto>_{Color,Normal,Roughness}.png (1024x1024, normal OpenGL),
# troca o material do objeto por um Principled com as imagens e reexporta o FBX com as texturas embutidas.
# Só as malhas de corpo/rocha recebem textura: cristais e olhos continuam com Glass/Neon no Roblox
# (uma SurfaceAppearance tiraria o vidro e o brilho).
import os

exec(open("C:/Users/raaul/OneDrive/Documentos/UltimaExpedicao/assets/blender/scripts/common.py").read())

TEX_DIR = REPO + "/assets/textures"
RES = 1024

# Estilos de superfície: tons base, cor das rachaduras, veio mineral e escala (em studs)
STYLES = {
    "carapaca": dict(dark="#1E2633", light="#46566B", crack="#10151C", edge="#7C8EA6", vein="#3FE0D0",
                     vein_amount=0.35, noise_scale=1.1, cell_scale=1.8, rough=(0.45, 0.8)),
    "pele": dict(dark="#1B1E26", light="#3A3F4D", crack="#0D0F14", edge="#6A6F85", vein="#A45CFF",
                 vein_amount=0.3, noise_scale=1.4, cell_scale=2.6, rough=(0.55, 0.85)),
    "rocha": dict(dark="#334050", light="#5E6F84", crack="#1B232D", edge="#8D9DB2", vein="#3FE0D0",
                  vein_amount=0.15, noise_scale=0.9, cell_scale=1.2, rough=(0.7, 0.95)),
}


def rgba(h):
    return hex_to_linear(h)


def build_procedural(mat, style):
    st = STYLES[style]
    nt = mat.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    L = nt.links.new
    out = N("ShaderNodeOutputMaterial")
    bsdf = N("ShaderNodeBsdfPrincipled")
    L(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tc = N("ShaderNodeTexCoord")

    # Ruído grande: variação de tom
    noise = N("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = st["noise_scale"]
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.6
    L(tc.outputs["Object"], noise.inputs["Vector"])
    ramp = N("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = rgba(st["dark"])
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = rgba(st["light"])
    L(noise.outputs["Fac"], ramp.inputs["Fac"])

    # Placas/rachaduras: distância à borda do Voronoi
    vor = N("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = st["cell_scale"]
    L(tc.outputs["Object"], vor.inputs["Vector"])
    crack = N("ShaderNodeMapRange")  # 1 na rachadura, 0 longe dela
    crack.inputs["From Min"].default_value = 0.0
    crack.inputs["From Max"].default_value = 0.035
    crack.inputs["To Min"].default_value = 1.0
    crack.inputs["To Max"].default_value = 0.0
    L(vor.outputs["Distance"], crack.inputs["Value"])

    # Veios minerais: um segundo Voronoi mais largo, mascarado por ruído
    vor2 = N("ShaderNodeTexVoronoi")
    vor2.feature = "DISTANCE_TO_EDGE"
    vor2.inputs["Scale"].default_value = st["cell_scale"] * 0.45
    L(tc.outputs["Object"], vor2.inputs["Vector"])
    vein = N("ShaderNodeMapRange")
    vein.inputs["From Min"].default_value = 0.0
    vein.inputs["From Max"].default_value = 0.02
    vein.inputs["To Min"].default_value = 1.0
    vein.inputs["To Max"].default_value = 0.0
    L(vor2.outputs["Distance"], vein.inputs["Value"])
    vnoise = N("ShaderNodeTexNoise")
    vnoise.inputs["Scale"].default_value = 0.6
    L(tc.outputs["Object"], vnoise.inputs["Vector"])
    vmask = N("ShaderNodeMapRange")
    vmask.inputs["From Min"].default_value = 0.5
    vmask.inputs["From Max"].default_value = 0.65
    L(vnoise.outputs["Fac"], vmask.inputs["Value"])
    vein_amt = N("ShaderNodeMath")
    vein_amt.operation = "MULTIPLY"
    L(vein.outputs["Result"], vein_amt.inputs[0])
    L(vmask.outputs["Result"], vein_amt.inputs[1])
    vein_scaled = N("ShaderNodeMath")
    vein_scaled.operation = "MULTIPLY"
    vein_scaled.inputs[1].default_value = st["vein_amount"]
    L(vein_amt.outputs["Value"], vein_scaled.inputs[0])

    # Bordas convexas mais claras (pointiness) e cavidades escuras (AO)
    geo = N("ShaderNodeNewGeometry")
    edge = N("ShaderNodeMapRange")
    edge.inputs["From Min"].default_value = 0.5
    edge.inputs["From Max"].default_value = 0.62
    L(geo.outputs["Pointiness"], edge.inputs["Value"])
    edge_amt = N("ShaderNodeMath")
    edge_amt.operation = "MULTIPLY"
    edge_amt.inputs[1].default_value = 0.45
    L(edge.outputs["Result"], edge_amt.inputs[0])
    ao = N("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.inputs["Distance"].default_value = 0.6

    def mix(fac_socket, a_socket, b_color, blend="MIX"):
        m = N("ShaderNodeMix")
        m.data_type = "RGBA"
        m.blend_type = blend
        L(fac_socket, m.inputs["Factor"])
        L(a_socket, m.inputs[6])
        m.inputs[7].default_value = rgba(b_color) if isinstance(b_color, str) else b_color
        return m

    c1 = mix(edge_amt.outputs["Value"], ramp.outputs["Color"], st["edge"])
    crack_amt = N("ShaderNodeMath")
    crack_amt.operation = "MULTIPLY"
    crack_amt.inputs[1].default_value = 0.85
    L(crack.outputs["Result"], crack_amt.inputs[0])
    c2 = mix(crack_amt.outputs["Value"], c1.outputs[2], st["crack"])
    c3 = mix(vein_scaled.outputs["Value"], c2.outputs[2], st["vein"])
    ao_mix = N("ShaderNodeMix")
    ao_mix.data_type = "RGBA"
    ao_mix.blend_type = "MULTIPLY"
    ao_mix.inputs["Factor"].default_value = 0.8
    L(c3.outputs[2], ao_mix.inputs[6])
    L(ao.outputs["AO"], ao_mix.inputs[7])
    L(ao_mix.outputs[2], bsdf.inputs["Base Color"])

    # Rugosidade: ruído + rachaduras mais ásperas, veios mais lisos
    rmap = N("ShaderNodeMapRange")
    rmap.inputs["To Min"].default_value = st["rough"][0]
    rmap.inputs["To Max"].default_value = st["rough"][1]
    L(noise.outputs["Fac"], rmap.inputs["Value"])
    radd = N("ShaderNodeMath")
    radd.operation = "ADD"
    radd.use_clamp = True
    L(rmap.outputs["Result"], radd.inputs[0])
    rcr = N("ShaderNodeMath")
    rcr.operation = "MULTIPLY"
    rcr.inputs[1].default_value = 0.15
    L(crack.outputs["Result"], rcr.inputs[0])
    L(rcr.outputs["Value"], radd.inputs[1])
    rsub = N("ShaderNodeMath")
    rsub.operation = "SUBTRACT"
    rsub.use_clamp = True
    L(radd.outputs["Value"], rsub.inputs[0])
    L(vein_scaled.outputs["Value"], rsub.inputs[1])
    L(rsub.outputs["Value"], bsdf.inputs["Roughness"])

    # Relevo: rachaduras afundadas + granulado fino
    fine = N("ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = 9.0
    fine.inputs["Detail"].default_value = 4.0
    L(tc.outputs["Object"], fine.inputs["Vector"])
    hsum = N("ShaderNodeMath")
    hsum.operation = "MULTIPLY_ADD"
    L(fine.outputs["Fac"], hsum.inputs[0])
    hsum.inputs[1].default_value = 0.25
    hinv = N("ShaderNodeMath")
    hinv.operation = "SUBTRACT"
    hinv.inputs[0].default_value = 1.0
    L(crack.outputs["Result"], hinv.inputs[1])
    L(hinv.outputs["Value"], hsum.inputs[2])
    bump = N("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.6
    bump.inputs["Distance"].default_value = 0.05
    L(hsum.outputs["Value"], bump.inputs["Height"])
    L(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = 0.0
    return bsdf


def uv_unwrap(ob):
    win = bpy.context.window_manager.windows[0]
    sc = bpy.context.scene
    vl = sc.view_layers[0]
    for o in sc.objects:
        o.select_set(False)
    vl.objects.active = ob
    ob.select_set(True)
    area = next((a for a in win.screen.areas if a.type == "VIEW_3D"), None)
    region = next((r for r in area.regions if r.type == "WINDOW"), None) if area else None
    with bpy.context.temp_override(window=win, area=area, region=region, scene=sc, view_layer=vl,
                                   active_object=ob, object=ob, selected_objects=[ob], selected_editable_objects=[ob]):
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.01, area_weight=0.0, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode="OBJECT")


def new_image(name, color_space):
    img = bpy.data.images.get(name)
    if img:
        bpy.data.images.remove(img)
    img = bpy.data.images.new(name, RES, RES, alpha=False, float_buffer=False)
    img.colorspace_settings.name = color_space
    return img


def bake(ob, bake_type, img):
    mat = ob.data.materials[0]
    nt = mat.node_tree
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = img
    nt.nodes.active = node
    node.select = True
    sc = bpy.context.scene
    win = bpy.context.window_manager.windows[0]
    vl = sc.view_layers[0]
    for o in sc.objects:
        o.select_set(False)
    vl.objects.active = ob
    ob.select_set(True)
    kwargs = dict(type=bake_type, margin=8, use_clear=True)
    if bake_type == "DIFFUSE":
        kwargs["pass_filter"] = {"COLOR"}
    if bake_type == "NORMAL":
        kwargs["normal_space"] = "TANGENT"
    with bpy.context.temp_override(window=win, scene=sc, view_layer=vl, active_object=ob, object=ob,
                                   selected_objects=[ob], selected_editable_objects=[ob]):
        bpy.ops.object.bake(**kwargs)
    nt.nodes.remove(node)


def texture_object(ob, style, model):
    os.makedirs(f"{TEX_DIR}/{model}", exist_ok=True)
    uv_unwrap(ob)
    work = bpy.data.materials.new(f"{ob.name}_Procedural")
    work.use_nodes = True
    build_procedural(work, style)
    old = ob.data.materials[0]
    ob.data.materials[0] = work
    paths = {}
    for kind, btype, cs in (("Color", "DIFFUSE", "sRGB"), ("Roughness", "ROUGHNESS", "Non-Color"), ("Normal", "NORMAL", "Non-Color")):
        img = new_image(f"{ob.name}_{kind}", cs)
        bake(ob, btype, img)
        path = f"{TEX_DIR}/{model}/{ob.name}_{kind}.png"
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        paths[kind] = (img, path)
    # Material final: só imagens (é o que vai no FBX)
    final = bpy.data.materials.new(f"{ob.name}_PBR")
    final.use_nodes = True
    nt = final.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = paths["Color"][0]
    tr = nt.nodes.new("ShaderNodeTexImage"); tr.image = paths["Roughness"][0]
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = paths["Normal"][0]
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = 0.0
    ob.data.materials[0] = final
    if old and old.users == 0:
        bpy.data.materials.remove(old)
    return paths


def setup_bake_engine():
    sc = bpy.context.scene
    try:
        sc.render.engine = "CYCLES"
    except TypeError as e:
        print("engine:", e)
    sc.cycles.samples = 32
    try:
        sc.cycles.device = "GPU"
    except Exception:
        pass
    sc.render.bake.margin = 8


def export_textured(name, anim):
    """FBX com as texturas embutidas (Path Mode: Copy + Embed)."""
    objs = [o for o in bpy.context.scene.objects if o.type in {"MESH", "ARMATURE", "EMPTY"} and not o.name.startswith("Preview_")]
    win = bpy.context.window_manager.windows[0]
    with bpy.context.temp_override(window=win, scene=bpy.context.scene, view_layer=bpy.context.scene.view_layers[0],
                                   selected_objects=objs, active_object=objs[0]):
        bpy.ops.export_scene.fbx(
            filepath=f"{FBX_DIR}/{name}.fbx", use_selection=True, object_types={"EMPTY", "MESH", "ARMATURE"},
            global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
            axis_forward="-Z", axis_up="Y", use_mesh_modifiers=True, mesh_smooth_type="FACE",
            add_leaf_bones=False, bake_anim=anim, bake_anim_use_all_actions=anim, bake_anim_use_nla_strips=False,
            bake_anim_force_startend_keying=True, bake_anim_simplify_factor=0.0,
            path_mode="COPY", embed_textures=True,
        )
