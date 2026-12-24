"""Authored river cross-sections and separate shore meshes for Blender staging.

No Roblox Terrain or production files. Materials use the project's licensed PBR
maps. This builds the bed and soil infill between the separately modelled rocks.
"""
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
WATER_LEVEL = -11.7
WATER_OVERLAP = 1.25
SHORE_INNER_DEPTH = .30
RIVER = [(-104,47),(-81,15),(-63,-21),(-48,-52),(-39,-70),(-27,-92),
         (-32,-116),(-56,-140),(-60,-168),(-39,-200),(-21,-232)]


def catmull(a, b, c, d, t):
    return tuple(.5 * (2*b[k]+(-a[k]+c[k])*t+(2*a[k]-5*b[k]+4*c[k]-d[k])*t*t+
                      (-a[k]+3*b[k]-3*c[k]+d[k])*t*t*t) for k in range(2))


def samples():
    points = []
    for i in range(len(RIVER)-1):
        for step in range(8):
            points.append(catmull(RIVER[max(0,i-1)],RIVER[i],RIVER[i+1],RIVER[min(len(RIVER)-1,i+2)],step/8))
    points.append(RIVER[-1])
    result = []
    for i,(x,z) in enumerate(points):
        a,b = points[max(0,i-1)],points[min(len(points)-1,i+1)]
        dx,dz = b[0]-a[0], b[1]-a[1]
        length = math.hypot(dx,dz)
        result.append((x,z,-dz/length,dx/length,8.35+.55*math.sin(i*.14)+.25*math.cos(i*.31)+.23*math.sin(i*1.7)))
    return result


def bank_reaches(rows, side):
    """Keep the inside offset below the local radius of curvature.

    A fixed-width ribbon folds when its inward offset exceeds the bend radius.
    Limit only that side, then spread the reduction along arc length so the
    transition itself cannot introduce a sudden pinched row.
    """
    preferred_extra=1.6+(27-1.6)*1.25
    limits=[row[4]+preferred_extra for row in rows]
    for i in range(1,len(rows)-1):
        a=(rows[i][0]-rows[i-1][0],rows[i][1]-rows[i-1][1])
        b=(rows[i+1][0]-rows[i][0],rows[i+1][1]-rows[i][1])
        denominator=math.hypot(*a)*math.hypot(*b)*math.hypot(a[0]+b[0],a[1]+b[1])
        curvature=2*(a[0]*b[1]-a[1]*b[0])/denominator if denominator else 0
        if curvature*side>1e-6:
            limits[i]=min(limits[i],.70/abs(curvature))
    for direction in (range(1,len(rows)),range(len(rows)-2,-1,-1)):
        for i in direction:
            previous=i-1 if direction.step>0 else i+1
            length=math.hypot(rows[i][0]-rows[previous][0],rows[i][1]-rows[previous][1])
            limits[i]=min(limits[i],limits[previous]+length*.28)
    # Round the slope breaks in the arc-length envelope. A positive kernel can
    # lift the tightest bend above its safe cap; translating the entire result
    # down by the maximum overshoot preserves smoothness AND every original cap.
    # Pointwise clipping here would restore the very shoulders we are removing.
    arc=[0.0]
    for previous,row in zip(rows,rows[1:]):
        arc.append(arc[-1]+math.hypot(row[0]-previous[0],row[1]-previous[1]))
    sigma=10.0
    smooth=[]
    for position in arc:
        weights=[math.exp(-.5*((other-position)/sigma)**2) for other in arc]
        smooth.append(sum(weight*limit for weight,limit in zip(weights,limits))/sum(weights))
    downward=max(0.0,max(value-cap for value,cap in zip(smooth,limits)))
    limits=[value-downward for value in smooth]
    if any(limit<row[4]+2.25 for limit,row in zip(limits,rows)):
        raise ValueError("River bend too tight even for the shallow shore shelf")
    return limits


def pbr(name, directory, prefix, color_suffix, normal_suffix, rough_suffix, repeat=.18):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes,links = material.node_tree.nodes,material.node_tree.links
    shader = nodes.get("Principled BSDF")
    mapping = ground_mapping(nodes, links, repeat)
    images = []
    for suffix in (color_suffix,normal_suffix,rough_suffix):
        path = directory / (prefix+suffix)
        if not path.is_file(): raise FileNotFoundError(path)
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(str(path),check_existing=True)
        texture.projection = "FLAT"
        links.new(mapping,texture.inputs["Vector"])
        images.append(texture)
    links.new(images[0].outputs["Color"],shader.inputs["Base Color"])
    images[1].image.colorspace_settings.name = "Non-Color"
    images[2].image.colorspace_settings.name = "Non-Color"
    links.new(images[2].outputs["Color"],shader.inputs["Roughness"])
    normal = ground_normal(nodes, links, images[1].outputs["Color"])
    links.new(normal,shader.inputs["Normal"])
    return material


def ground_mapping(nodes, links, repeat=.2):
    uv = nodes.new("ShaderNodeUVMap"); uv.uv_map = "GroundUV"
    mapping = nodes.new("ShaderNodeVectorMath"); mapping.operation = "SCALE"
    mapping.inputs[3].default_value = repeat
    links.new(uv.outputs["UV"],mapping.inputs[0])
    return mapping.outputs["Vector"]


def ground_normal(nodes, links, color):
    normal = nodes.new("ShaderNodeNormalMap")
    normal.space = "TANGENT"; normal.uv_map = "GroundUV"
    normal.inputs["Strength"].default_value = .65
    links.new(color,normal.inputs["Color"])
    return normal.outputs["Normal"]


def ground_samples(nodes, links, source, mapping):
    images = [node.image for node in source.node_tree.nodes if node.type == "TEX_IMAGE" and node.image]
    color = next(image for image in images if image.colorspace_settings.name != "Non-Color")
    normal = next(image for image in images if "nor" in image.name.lower() and image.colorspace_settings.name == "Non-Color")
    rough = next(image for image in images if "rough" in image.name.lower() and image.colorspace_settings.name == "Non-Color")
    outputs = []
    for image in (color,normal,rough):
        texture = nodes.new("ShaderNodeTexImage"); texture.image = image
        texture.projection = "FLAT"
        links.new(mapping,texture.inputs["Vector"])
        outputs.append(texture.outputs["Color"])
    return outputs


def ground_mix(nodes, links, factor, a, b):
    mix = nodes.new("ShaderNodeMixRGB"); mix.blend_type = "MIX"; mix.use_clamp = False
    links.new(factor,mix.inputs[0]); links.new(a,mix.inputs[1]); links.new(b,mix.inputs[2])
    return mix.outputs[0]


def ground_uv(obj):
    """World XY on non-overhanging heightfields; real tangent basis for scan maps."""
    uv = obj.data.uv_layers.get("GroundUV") or obj.data.uv_layers.new(name="GroundUV")
    for loop in obj.data.loops:
        point = obj.matrix_world @ obj.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = (point.x,point.y)


def mesh_object(name, vertices, faces, materials, indices=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces); mesh.update()
    # Ensure upwards-facing soil and bed normals independent of bank side.
    for polygon in mesh.polygons:
        if polygon.normal.z < 0: polygon.flip()
        polygon.use_smooth = True
        if indices: polygon.material_index = indices[polygon.index]
    for material in materials: mesh.materials.append(material)
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(obj)
    ground_uv(obj)
    return obj


def water_material():
    material = bpy.data.materials.new("River water — depth and gentle ripples")
    material.use_nodes = True
    nodes,links = material.node_tree.nodes,material.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (.075,.19,.16,1)
    shader.inputs["Roughness"].default_value = .115
    shader.inputs["IOR"].default_value = 1.333
    shader.inputs["Transmission Weight"].default_value = .92
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 1.2
    noise.inputs["Detail"].default_value = 2.3
    geometry = nodes.new("ShaderNodeNewGeometry")
    links.new(geometry.outputs["Position"],noise.inputs["Vector"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = .13; bump.inputs["Distance"].default_value = .045
    links.new(noise.outputs["Fac"],bump.inputs["Height"])
    links.new(bump.outputs["Normal"],shader.inputs["Normal"])
    return material


def shore_material(gravel, sand, grass):
    """Feather scanned surfaces with a per-vertex distance mask, not hard stripes."""
    material=bpy.data.materials.new("Shore — irregular gravel sand grass transition")
    material.use_nodes=True
    nodes,links=material.node_tree.nodes,material.node_tree.links
    shader=nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value=.88
    geometry=nodes.new("ShaderNodeNewGeometry")
    mapping=ground_mapping(nodes,links)
    samples=[ground_samples(nodes,links,source,mapping) for source in (gravel,sand,grass)]
    attribute=nodes.new("ShaderNodeAttribute"); attribute.attribute_name="ShoreDistance"
    noise=nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value=.24; noise.inputs["Detail"].default_value=3
    links.new(geometry.outputs["Position"],noise.inputs["Vector"])
    multiply=nodes.new("ShaderNodeMath"); multiply.operation="MULTIPLY"; multiply.inputs[1].default_value=6
    links.new(noise.outputs["Fac"],multiply.inputs[0])
    add=nodes.new("ShaderNodeMath"); add.operation="ADD"
    links.new(attribute.outputs["Fac"],add.inputs[0]); links.new(multiply.outputs[0],add.inputs[1])
    previous=samples[0]
    for channels,lo,hi in ((samples[1],1.5,6.5),(samples[2],6,13)):
        ramp=nodes.new("ShaderNodeMapRange"); ramp.clamp=True
        ramp.inputs["From Min"].default_value=lo; ramp.inputs["From Max"].default_value=hi
        links.new(add.outputs[0],ramp.inputs["Value"])
        previous=[ground_mix(nodes,links,ramp.outputs["Result"],a,b) for a,b in zip(previous,channels)]
    links.new(previous[0],shader.inputs["Base Color"])
    links.new(ground_normal(nodes,links,previous[1]),shader.inputs["Normal"])
    links.new(previous[2],shader.inputs["Roughness"])
    return material


def scatter_grass(soil_objects, rows):
    """Small authored curved blades, shared as four instanced clump meshes."""
    rng=random.Random(30121)
    material=bpy.data.materials.new("Grass blade green")
    material.diffuse_color=(.055,.115,.027,1)
    material.use_nodes=True
    shader=material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=material.diffuse_color
    shader.inputs["Roughness"].default_value=.82
    shader.inputs["Subsurface Weight"].default_value=.07
    templates=[]
    for variant in range(4):
        vertices,faces=[],[]
        for blade in range(9):
            angle=rng.uniform(0,math.tau)
            dx,dy=math.cos(angle),math.sin(angle)
            width=rng.uniform(.035,.075); height=rng.uniform(.55,1.15)
            base=Vector((rng.uniform(-.14,.14),rng.uniform(-.14,.14),0))
            first=len(vertices)
            for step in range(4):
                t=step/4
                center=base+Vector((dx*.44*t*t,dy*.44*t*t,height*t))
                half=width*(1-t)*.5
                vertices.extend((tuple(center+Vector((-dy*half,dx*half,0))),tuple(center-Vector((-dy*half,dx*half,0)))))
            for step in range(3):
                a=first+step*2; faces.append((a,a+1,a+3,a+2))
            tip=base+Vector((dx*.44,dy*.44,height))
            tip_index=len(vertices); vertices.append(tuple(tip))
            faces.append((first+6,first+7,tip_index))
        mesh=bpy.data.meshes.new(f"GrassClumpTemplate_{variant}")
        mesh.from_pydata(vertices,[],faces); mesh.materials.append(material)
        for face in mesh.polygons: face.use_smooth=True
        templates.append(mesh)
    trees=[]
    for obj in soil_objects:
        obj.data.calc_loop_triangles()
        points=[obj.matrix_world@v.co for v in obj.data.vertices]
        trees.append(BVHTree.FromPolygons(points,[tuple(t.vertices) for t in obj.data.loop_triangles],all_triangles=True))
    count=0
    for i,(x,z,nx,nz,width) in enumerate(rows):
        for side in (-1,1):
            for strand in range(4):
                distance=rng.uniform(7,24)
                along=rng.uniform(-1.6,1.6)
                px=x+nx*side*(width+distance)+nz*along
                py=-z-nz*side*(width+distance)+nx*along
                hits=[tree.ray_cast(Vector((px,py,90)),Vector((0,0,-1)),150)[0] for tree in trees]
                hits=[hit for hit in hits if hit is not None]
                if not hits: continue
                height=max(hit.z for hit in hits)
                obj=bpy.data.objects.new(f"StudyGrass_{count:04d}",templates[count%len(templates)])
                bpy.context.scene.collection.objects.link(obj)
                obj.location=(px,py,height-.025)
                obj.rotation_euler.z=rng.uniform(0,math.tau)
                scale=rng.uniform(.7,1.6)
                obj.scale=(scale,scale,scale*rng.uniform(.8,1.2))
                count+=1
    return {"clumps":count,"shared_meshes":len(templates),"blades_per_clump":9,"source":"authored curved blade meshes; not downloaded scans"}


def mainland_material(grass, gravel, shore):
    """Large soil/grass patches unify the open hillside with the rocky ridge."""
    material=shore.copy(); material.name="Mainland — meadow pockets and rocky soil"
    material.use_nodes=True
    nodes,links=material.node_tree.nodes,material.node_tree.links
    shader=nodes.get("Principled BSDF"); shader.inputs["Roughness"].default_value=.92
    seam_color=shader.inputs["Base Color"].links[0].from_socket
    seam_normal=shader.inputs["Normal"].links[0].from_socket
    seam_roughness=shader.inputs["Roughness"].links[0].from_socket
    geometry=nodes.new("ShaderNodeNewGeometry")
    mapping=ground_mapping(nodes,links)
    samples=[ground_samples(nodes,links,source,mapping) for source in (grass,gravel)]
    noise=nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value=.045; noise.inputs["Detail"].default_value=2
    links.new(geometry.outputs["Position"],noise.inputs["Vector"])
    patches=nodes.new("ShaderNodeMapRange"); patches.clamp=True
    patches.inputs["From Min"].default_value=.35; patches.inputs["From Max"].default_value=.72
    patches.inputs["To Min"].default_value=.1; patches.inputs["To Max"].default_value=.6
    links.new(noise.outputs["Fac"],patches.inputs["Value"])
    mix=nodes.new("ShaderNodeMixRGB"); mix.blend_type="MIX"
    stone=nodes.new("ShaderNodeMixRGB"); stone.blend_type="MULTIPLY"; stone.inputs[0].default_value=1
    stone.inputs[2].default_value=(.48,.53,.45,1); links.new(samples[1][0],stone.inputs[1])
    links.new(patches.outputs["Result"],mix.inputs[0]); links.new(samples[0][0],mix.inputs[1]); links.new(stone.outputs[0],mix.inputs[2])
    blend=nodes.new("ShaderNodeAttribute"); blend.attribute_name="MainlandBlend"
    transition=nodes.new("ShaderNodeMixRGB"); links.new(blend.outputs["Fac"],transition.inputs[0])
    links.new(seam_color,transition.inputs[1]); links.new(mix.outputs[0],transition.inputs[2])
    links.new(transition.outputs[0],shader.inputs["Base Color"])
    encoded_normal=ground_mix(nodes,links,patches.outputs["Result"],samples[0][1],samples[1][1])
    roughness=ground_mix(nodes,links,patches.outputs["Result"],samples[0][2],samples[1][2])
    normal=ground_normal(nodes,links,encoded_normal)
    normal=ground_mix(nodes,links,blend.outputs["Fac"],seam_normal,normal)
    normalize=nodes.new("ShaderNodeVectorMath"); normalize.operation="NORMALIZE"
    links.new(normal,normalize.inputs[0]); links.new(normalize.outputs["Vector"],shader.inputs["Normal"])
    links.new(ground_mix(nodes,links,blend.outputs["Fac"],seam_roughness,roughness),shader.inputs["Roughness"])
    return material


def build():
    for obj in list(bpy.data.objects):
        if obj.name.startswith(("BuriedFoundation_","RiverRibbon_SCurve_","RiverBed_","ShoreLoft_","SakuraSoil_","OuterSoil_")):
            bpy.data.objects.remove(obj,do_unlink=True)
    kit = ROOT / "assets/environment/river_kit"
    gravel = pbr("Scanned river gravel",kit/"gravel","river_small_rocks","_diff_1k.jpg","_nor_gl_1k.jpg","_rough_1k.jpg")
    sand = pbr("Wet shore sand",kit/"sand","damp_sand","_diff_1k.jpg","_nor_gl_1k.jpg","_rough_1k.jpg",.24)
    grass_dir = ROOT / "assets/textures/scene/ground/Grass001"
    grass = pbr("Grass bank infill",grass_dir,"Grass001_1K-JPG","_Color.jpg","_NormalGL.jpg","_Roughness.jpg",.2)
    rows = samples()
    # A shallow pebble shelf rolls into a deeper channel, rather than a flat ribbon.
    bed_v,bed_f=[],[]
    fractions = (-1,-.82,-.5,0,.5,.82,1)
    depths = (SHORE_INNER_DEPTH,.65,1.65,2.4,1.65,.65,SHORE_INNER_DEPTH)
    for i,(x,z,nx,nz,width) in enumerate(rows):
        for fraction,depth in zip(fractions,depths):
            h = WATER_LEVEL-depth + (.07*math.sin(i*.65+fraction*4) if abs(fraction)<1 else 0)
            bed_v.append((x+nx*width*fraction,-z-nz*width*fraction,h))
    for i in range(len(rows)-1):
        for j in range(6): bed_f.append((i*7+j,i*7+j+1,(i+1)*7+j+1,(i+1)*7+j))
    bed = mesh_object("RiverBed_Gravel",bed_v,bed_f,[gravel])
    water_v = [(x+nx*(width+WATER_OVERLAP)*side,-z-nz*(width+WATER_OVERLAP)*side,WATER_LEVEL) for x,z,nx,nz,width in rows for side in (-1,1)]
    water_f = [(i*2,i*2+1,(i+1)*2+1,(i+1)*2) for i in range(len(rows)-1)]
    water = mesh_object("RiverRibbon_SCurve_DepthStudy",water_v,water_f,[water_material()])
    shores=[]
    blended_shore=shore_material(gravel,sand,grass)
    profile = ((0,-SHORE_INNER_DEPTH),(.75,-.10),(1.6,.38),(3,.8),(5.5,1.6),(9,3.0),(14,4.7),(20,6.7),(27,8.6))
    reach_stats={}
    for side in (-1,1):
        reaches=bank_reaches(rows,side)
        reach_stats[str(side)]={"min_total_offset":min(reaches),"max_total_offset":max(reaches),"compressed_rows":0}
        vertices,faces,distances=[],[],[]
        for i,(x,z,nx,nz,width) in enumerate(rows):
            spread=min(1,(reaches[i]-width-1.6)/((27-1.6)*1.25))
            if spread<.999: reach_stats[str(side)]["compressed_rows"]+=1
            for distance,rise in profile:
                irregular=1+min(1,distance/5)*(.16*math.sin(i*.22+side)+.075*math.sin(i*.61))
                if distance>1.6:
                    distance=1.6+(distance-1.6)*irregular*spread
                    rise=.38+(rise-.38)*math.sqrt(spread)
                wave = min(1,distance/9)*(.45*math.sin(i*.13+side)+.18*math.sin(i*.47))
                d = side*(width+distance)
                vertices.append((x+nx*d,-z-nz*d,WATER_LEVEL+rise+wave))
                distances.append(distance)
        columns=len(profile)
        for i in range(len(rows)-1):
            for j in range(columns-1):
                faces.append((i*columns+j,i*columns+j+1,(i+1)*columns+j+1,(i+1)*columns+j))
        shore=mesh_object(f"ShoreLoft_{side}",vertices,faces,[blended_shore])
        mask=shore.data.attributes.new("ShoreDistance",type="FLOAT",domain="POINT")
        for item,distance in zip(mask.data,distances): item.value=distance
        shores.append(shore)
    outer_soil=[]
    mainland=mainland_material(grass,gravel,blended_shore)
    for side,shore in zip((-1,1),shores):
        vertices,faces=[],[]
        for i in range(len(rows)):
            edge=shore.data.vertices[i*len(profile)+len(profile)-1].co
            for step in (0,.25,.6,1):
                # Three broad overlapping rises replace the flat apron. The
                # sine envelope leaves the shore seam and buried outer boundary
                # untouched, and changing Z cannot alter the proven XY winding.
                rises=sum(height*math.exp(-.5*((edge.y-center)/length)**2)
                          for center,length,height in ((48,30,7),(132,38,12),(222,34,10)))
                mound=math.sin(math.pi*step)*rises*(1 if side==-1 else .55)
                vertices.append((edge.x+(side*235-edge.x)*step,edge.y,edge.z-step*10+mound))
        for i in range(len(rows)-1):
            for j in range(3): faces.append((i*4+j,i*4+j+1,(i+1)*4+j+1,(i+1)*4+j))
        soil=mesh_object(f"OuterSoil_{side}",vertices,faces,[mainland])
        distance_mask=soil.data.attributes.new("ShoreDistance",type="FLOAT",domain="POINT")
        blend_mask=soil.data.attributes.new("MainlandBlend",type="FLOAT",domain="POINT")
        for i in range(len(rows)):
            edge_distance=shore.data.attributes["ShoreDistance"].data[i*len(profile)+len(profile)-1].value
            for j,step in enumerate((0,.25,.6,1)):
                distance_mask.data[i*4+j].value=edge_distance+step*30
                blend_mask.data[i*4+j].value=min(1,step*4)
        outer_soil.append(soil)
    # A separate authored soil cap closes the sakura's foundation among its rocks.
    rim = [(-23,-35),(-5,-52),(27,-54),(53,-29),(57,4),(33,29),(2,31),(-21,7)]
    vertices = [(19,17,-6.8)]
    # Coordinates are already Blender horizontal X/Y (Roblox X/-Z).
    for radius,height in ((.42,-7.0),(1,-10.0)):
        for x,y in rim:
            vertices.append((19+(x-19)*radius,17+(y-17)*radius,height))
    faces=[]
    for j in range(8):
        faces.append((0,1+j,1+(j+1)%8))
        faces.append((1+j,9+j,9+(j+1)%8,1+(j+1)%8))
    island = mesh_object("SakuraSoil_AuthoredCap",vertices,faces,[grass])
    # Bring the existing scanned boulders into the new soil. Half their height
    # remains buried; this keeps the original meshes and avoids stretched forms.
    placed_rocks=0
    soil_trees=[]
    for soil in (*shores,*outer_soil,island):
        soil.data.calc_loop_triangles()
        soil_trees.append(BVHTree.FromPolygons([soil.matrix_world@v.co for v in soil.data.vertices],
                          [tuple(t.vertices) for t in soil.data.loop_triangles],all_triangles=True))
    rock_probe_misses=[]
    for obj in bpy.context.scene.objects:
        if obj.type!="MESH" or not obj.name.startswith("ScannedRock_") or "tree_" in obj.name: continue
        points=[obj.matrix_world@Vector(corner) for corner in obj.bound_box]
        x,z=obj.location.x,-obj.location.y
        hits=[tree.ray_cast(Vector((x,-z,100)),Vector((0,0,-1)),180)[0] for tree in soil_trees]
        hits=[hit.z for hit in hits if hit is not None]
        if not hits:
            rock_probe_misses.append(obj.name)
            continue
        height=max(p.z for p in points)-min(p.z for p in points)
        obj.location.z+=(max(hits)-height*.5)-min(p.z for p in points)
        placed_rocks+=1
    for obj in (bed,water,*shores,*outer_soil,island):
        obj.data.calc_loop_triangles()
    grass_geometry=scatter_grass([*shores,island],rows)
    return {"water_y":WATER_LEVEL,"sample_count":len(rows),"bed_depth_range":[min(depths),max(depths)],
            "mesh_counts":{obj.name:len(obj.data.loop_triangles) for obj in (bed,water,*shores,*outer_soil,island)},"rock_soil_placements":placed_rocks,"rock_probe_misses":rock_probe_misses,"bank_reaches":reach_stats,"grass":grass_geometry,
            "limitations":["bank intersections at tight bends require review","ground uses planar UV tangent normals; exported rims need a separate UV/material review","no runtime import"]}
