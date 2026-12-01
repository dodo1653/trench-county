# Back-face check for converted car bases (Roblox culls back faces; Cycles hides them). Run after a conv script:
#   blender -b --python m4_conv.py --python cullcheck.py   (env SKIP_RENDER=1, BF_VIEWS=a,b, CULL=1 = back faces transparent, else red)
import bpy, os, sys
sys.path.insert(0, r"D:\cooks\rbxfun-assets\blender")
import surfkit as S
S.studio()
# every back face renders flat red: what Roblox would cull
done = set()
for o in bpy.context.scene.objects:
    if o.type != "MESH": continue
    for m in o.data.materials:
        if not m or m.name in done or not m.use_nodes: continue
        done.add(m.name)
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        src = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None
        if not src: continue
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        if os.environ.get("CULL"):
            em = nt.nodes.new("ShaderNodeBsdfTransparent")
        else:
            em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = (1, 0, 0, 1); em.inputs[1].default_value = 3
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(geo.outputs["Backfacing"], mix.inputs[0]); nt.links.new(src, mix.inputs[1]); nt.links.new(em.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs["Surface"])
if os.environ.get("CABLIGHT"):          # a light inside a closed cabin (x,y,z)
    ld = bpy.data.lights.new("cab", "AREA"); ld.energy = 80; ld.size = 1.2
    lo = bpy.data.objects.new("cab", ld); bpy.context.scene.collection.objects.link(lo)
    lo.location = tuple(float(v) for v in os.environ["CABLIGHT"].split(","))
os.environ["VIEWS"] = os.environ.get("BF_VIEWS", "front34,rear34,side")
S.shoot("M4BF", {
    "front34": ((5.6, -4.4, 1.4), (0.2, 0, 0.6), 55),
    "rear34": ((-5.4, -4.2, 1.5), (-0.3, 0, 0.6), 55),
    "side": ((0.0, 7.5, 0.7), (0.0, 0.0, 0.6), 40),
    "fender": ((2.4, 2.6, 0.9), (1.2, 0.8, 0.6), 35),
    "wheelc": ((1.9, 2.4, 0.45), (1.53, 0.79, 0.34), 30),
    "r34w": ((2.2, 2.2, 0.5), (1.387, 0.72, 0.35), 30),
    "r34c": ((0.1, 0.05, 1.12), (0.9, -0.3, 0.86), 30),
    "r34pov": ((-0.08, -0.32, 1.02), (0.7, -0.30, 0.82), 18),
    "r34back": ((0.5, 0.0, 1.0), (-1.0, 0.0, 0.7), 18),
    "r34door": ((0.0, -0.32, 1.0), (0.3, 0.9, 0.6), 20),
    "r34doorR": ((0.0, -0.1, 1.0), (0.2, -0.95, 0.6), 20),
    "grillec": ((3.6, -0.9, 0.8), (2.3, 0.0, 0.62), 32),
    "exh": ((-3.6, -1.1, 0.45), (-2.3, -0.3, 0.32), 32),
}, samples=8, size=(1200, 675))
