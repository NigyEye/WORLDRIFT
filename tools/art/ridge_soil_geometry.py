"""A separate Blender soil-infill model behind/under the scanned rock ridge.

Authored crest and cross-sections close gaps between boulders. This is a mesh
asset, not Roblox Terrain, and is never installed by this script.
"""
import math
from pathlib import Path

import bpy

ROOT=Path(__file__).resolve().parents[2]


def material():
    mat=bpy.data.materials.new("Ridge soil — grass and exposed scree")
    mat.use_nodes=True
    nodes,links=mat.node_tree.nodes,mat.node_tree.links
    shader=nodes.get("Principled BSDF"); shader.inputs["Roughness"].default_value=.9
    geometry=nodes.new("ShaderNodeNewGeometry")
    mapping=nodes.new("ShaderNodeVectorMath"); mapping.operation="SCALE"; mapping.inputs[3].default_value=.1
    links.new(geometry.outputs["Position"],mapping.inputs[0])
    images=[]
    for path in (ROOT/"assets/environment/river_kit/gravel/river_small_rocks_diff_1k.jpg",
                 ROOT/"assets/textures/scene/ground/Grass001/Grass001_1K-JPG_Color.jpg"):
        tex=nodes.new("ShaderNodeTexImage"); tex.image=bpy.data.images.load(str(path),check_existing=True)
        tex.projection="BOX"; tex.projection_blend=.4
        links.new(mapping.outputs["Vector"],tex.inputs["Vector"]); images.append(tex)
    split=nodes.new("ShaderNodeSeparateXYZ"); links.new(geometry.outputs["Normal"],split.inputs[0])
    ramp=nodes.new("ShaderNodeMapRange"); ramp.clamp=True
    ramp.inputs["From Min"].default_value=.68; ramp.inputs["From Max"].default_value=.95
    links.new(split.outputs["Z"],ramp.inputs["Value"])
    mix=nodes.new("ShaderNodeMixRGB"); mix.blend_type="MIX"
    grass_amount=nodes.new("ShaderNodeMath"); grass_amount.operation="MULTIPLY"; grass_amount.inputs[1].default_value=.28
    links.new(ramp.outputs["Result"],grass_amount.inputs[0])
    links.new(grass_amount.outputs[0],mix.inputs[0])
    links.new(images[0].outputs["Color"],mix.inputs[1]); links.new(images[1].outputs["Color"],mix.inputs[2])
    darken=nodes.new("ShaderNodeMixRGB"); darken.blend_type="MULTIPLY"; darken.inputs[0].default_value=1
    darken.inputs[2].default_value=(.48,.52,.56,1)
    links.new(mix.outputs[0],darken.inputs[1]); links.new(darken.outputs[0],shader.inputs["Base Color"])
    bump=nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value=.2; bump.inputs["Distance"].default_value=.12
    links.new(mix.outputs[0],bump.inputs["Height"]); links.new(bump.outputs["Normal"],shader.inputs["Normal"])
    return mat


def build():
    controls=[(-245,235,-10),(-210,245,2),(-190,251,7),(-170,257,10),
              (-150,263,5),(-130,270,12),(-110,278,7),(-90,286,10),
              (-70,294,4),(-50,301,7),(-30,309,2),(0,316,0),(35,324,-6),(70,330,-12)]
    rows=[]
    for i in range(len(controls)-1):
        a,b,c,d=controls[max(0,i-1)],controls[i],controls[i+1],controls[min(len(controls)-1,i+2)]
        for step in range(8):
            t=step/8
            rows.append(tuple(.5*(2*b[k]+(-a[k]+c[k])*t+(2*a[k]-5*b[k]+4*c[k]-d[k])*t*t+
                                  (-a[k]+3*b[k]-3*c[k]+d[k])*t*t*t) for k in range(3)))
    rows.append(controls[-1])
    vertices,faces=[],[]
    columns=25
    for i,(x,y,crest) in enumerate(rows):
        for j in range(columns):
            t=(j/(columns-1))*2-1
            profile=max(0,math.cos(t*math.pi/2))**1.7
            roughness=(.55*math.sin(x*.31+t*5)+.28*math.sin(x*.71-t*9))*profile
            vertices.append((x,y+t*(65 if t<0 else 78),-12+(crest+12)*profile+roughness))
    for i in range(len(rows)-1):
        for j in range(columns-1): faces.append((i*columns+j,(i+1)*columns+j,(i+1)*columns+j+1,i*columns+j+1))
    # Close the underside. The photographed boulders form the visible rocky
    # accents, while this buried soil model supplies a continuous hillside.
    boundary=[i*columns for i in range(len(rows))]
    boundary.extend((len(rows)-1)*columns+j for j in range(1,columns))
    boundary.extend(i*columns+columns-1 for i in reversed(range(len(rows)-1)))
    boundary.extend(j for j in reversed(range(1,columns-1)))
    bottom=[]
    for index in boundary:
        x,y,z=vertices[index]; bottom.append(len(vertices)); vertices.append((x,y,-20))
    for i in range(len(boundary)):
        nxt=(i+1)%len(boundary)
        faces.append((boundary[i],bottom[i],bottom[nxt],boundary[nxt]))
    faces.append(tuple(reversed(bottom)))
    mesh=bpy.data.meshes.new("RidgeSoilInfill")
    mesh.from_pydata(vertices,[],faces); mesh.update(); mesh.materials.append(material())
    for face in mesh.polygons: face.use_smooth=True
    obj=bpy.data.objects.new("RidgeSoilInfill",mesh); bpy.context.scene.collection.objects.link(obj)
    mesh.calc_loop_triangles()
    return {"name":obj.name,"triangles":len(mesh.loop_triangles),"crest_controls":controls,
            "role":"authored buried soil infill joining the separate scanned boulders"}
