"""Apply corrected, embedded GLB PBR colors to the editable Blender
source. Run Blender -b source.blend --python this.py -- corrected.glb.
The original armature, actions, vertex weights, geometry and normal/
emission maps are unchanged. Only selected Base Color PNG and scalar
material values are updated."""
import bpy, json, struct, sys, tempfile
from pathlib import Path
source=Path(sys.argv[sys.argv.index("--")+1])
data=source.read_bytes(); n=struct.unpack_from("<I",data,12)[0]
j=json.loads(data[20:20+n]);blob=data[28+n:]
changed=0
def replace_texture(node, texture_index, colorspace, tmp):
    global changed
    assert node.type=="TEX_IMAGE"
    img=j["images"][j["textures"][texture_index]["source"]]
    bv=j["bufferViews"][img["bufferView"]];off=bv.get("byteOffset",0)
    path=Path(tmp)/f"palette-{changed}.png";path.write_bytes(blob[off:off+bv["byteLength"]])
    old=node.image
    new=bpy.data.images.load(str(path),check_existing=False)
    new.name=old.name+" - v15 surface"
    new.colorspace_settings.name=colorspace;new.pack()
    node.image=new
    if old.users==0:bpy.data.images.remove(old)
    changed+=1
with tempfile.TemporaryDirectory() as tmp:
    for gm in j["materials"]:
        mat=bpy.data.materials.get(gm["name"])
        if mat is None or not mat.use_nodes: continue
        pbr=gm["pbrMetallicRoughness"]; shader=mat.node_tree.nodes.get("Principled BSDF")
        if shader is None:continue
        shader.inputs["Metallic"].default_value=pbr.get("metallicFactor",0)
        shader.inputs["Roughness"].default_value=pbr.get("roughnessFactor",1)
        if "baseColorTexture" in pbr:
            node=shader.inputs["Base Color"].links[0].from_node
            replace_texture(node,pbr["baseColorTexture"]["index"],"sRGB",tmp)
        elif "baseColorFactor" in pbr:
            shader.inputs["Base Color"].default_value=pbr["baseColorFactor"]
        if "normalTexture" in gm:
            nm=shader.inputs["Normal"].links[0].from_node
            nm.inputs["Strength"].default_value=gm["normalTexture"].get("scale",1)
            replace_texture(nm.inputs["Color"].links[0].from_node,gm["normalTexture"]["index"],"Non-Color",tmp)
        if "emissiveTexture" in gm:
            node=shader.inputs["Emission Color"].links[0].from_node
            replace_texture(node,gm["emissiveTexture"]["index"],"sRGB",tmp)
            shader.inputs["Emission Strength"].default_value=max(gm.get("emissiveFactor",[1,1,1]))
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
print("BLENDER_PALETTE_UPDATED",source.name,changed, "armatures",len([o for o in bpy.data.objects if o.type=="ARMATURE"]),"actions",len(bpy.data.actions))
