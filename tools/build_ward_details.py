"""Bake the modeled detail layer for the neighborhood GLBs.

Run from the repository root with Blender 4.3 or later:
    blender --background --factory-startup --python tools/build_ward_details.py
"""

from dataclasses import dataclass
from math import cos, pi, sin
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree


ROOT = Path(__file__).resolve().parents[1]
UP = Vector((0, 0, 1))
PLANES = [
    (Vector((1, 0, 0)), Vector((0, 1, 0))),
    (Vector((-1, 0, 0)), Vector((0, -1, 0))),
    (Vector((0, 1, 0)), Vector((-1, 0, 0))),
    (Vector((0, -1, 0)), Vector((1, 0, 0))),
]
FINISHES = {
    "Masonry": (0.88, 0.0),
    "Wood": (0.74, 0.0),
    "Painted iron": (0.58, 0.18),
    "Bare ground": (0.92, 0.0),
    "Leaves": (0.82, 0.0),
}
FAMILIES = {
    "architecture": {"annex", "building", "casinha", "church", "house", "kiosk", "shop", "warehouse"},
    "vehicles": {"bus", "car", "empilhadeira", "taxi", "truck", "van"},
    "decks": {"boardwalk", "dock", "overpass", "pallet", "pier", "station", "subway", "yard"},
    "wood": {"bench", "box", "crate", "fence", "gangorra", "park", "stall"},
    "sheet-metal": {"barrel", "barrier", "container", "control", "crane", "radar", "ship", "stop"},
    "foliage": {"background", "backyard", "lawn", "orange", "palm", "pink", "pot", "potted", "purple", "shrub", "tree", "yellow"},
    "furniture": {"bebedouro", "blue", "fountain", "lamp", "planter", "red", "stand", "telefone", "traffic", "trash"},
    "recreation": {"balanco", "ball", "boat", "buoy", "coreto", "escorregador", "shade", "playground"},
}

def linear(channel):
    return channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4


def tint(color, multiplier):
    return tuple(max(0.005, min(1.0, channel * multiplier)) for channel in color)


def srgb(hex_color):
    return tuple(linear(int(hex_color[index:index + 2], 16) / 255) for index in (0, 2, 4))


IRON = srgb("4f5753")
ZINC = srgb("939689")
BRONZE = srgb("986c45")


def material(label, roughness, metallic):
    value = bpy.data.materials.new(label)
    value.use_nodes = True
    shader = value.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    colors = value.node_tree.nodes.new("ShaderNodeVertexColor")
    colors.layer_name = "Finish"
    value.node_tree.links.new(colors.outputs["Color"], shader.inputs["Base Color"])
    return value


@dataclass
class FaceHit:
    point: Vector
    normal: Vector
    color: tuple


class Model:
    def __init__(self, objects):
        vertices, polygons, colors = [], [], []
        palettes = {}
        for obj in objects:
            if obj.type != 'MESH':
                continue
            data = obj.data
            start = len(vertices)
            vertices.extend(obj.matrix_world @ vert.co for vert in data.vertices)
            uv = data.uv_layers.active
            for poly in data.polygons:
                polygons.append(tuple(start + index for index in poly.vertices))
                source = data.materials[poly.material_index] if data.materials else None
                if source not in palettes:
                    palettes[source] = self.read_material(source)
                image, color = palettes[source]
                if image and uv:
                    width, height, pixels = image
                    location = sum((uv.data[index].uv for index in poly.loop_indices), Vector((0, 0))) / len(poly.loop_indices)
                    x = min(width - 1, max(0, int(location.x * width)))
                    y = min(height - 1, max(0, int(location.y * height)))
                    offset = 4 * (y * width + x)
                    color = tuple(linear(channel) for channel in pixels[offset:offset + 3])
                colors.append(color)
        minimum = Vector([min(point[i] for point in vertices) for i in range(3)])
        maximum = Vector([max(point[i] for point in vertices) for i in range(3)])
        scale = max(maximum - minimum)
        anchor = (minimum + maximum) / 2
        anchor.z = minimum.z
        self.size = (maximum - minimum) / scale
        self.colors = colors
        self.points = [(point - anchor) / scale for point in vertices]
        self.polygons = polygons
        self.bvh = BVHTree.FromPolygons(self.points, polygons)

    @staticmethod
    def read_material(source):
        if source and source.node_tree:
            for node in source.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image and node.image.size[0] <= 64:
                    return (*node.image.size[:], node.image.pixels[:]), (0.25, 0.25, 0.25)
            shader = source.node_tree.nodes.get("Principled BSDF")
            if shader:
                return None, tuple(shader.inputs["Base Color"].default_value[:3])
        return None, (0.25, 0.25, 0.25)

    def cast(self, point, outward):
        hit, direction, face, _ = self.bvh.ray_cast(point + outward * 1.5, -outward, 3.0)
        if hit is None or direction.dot(outward) < 0.12:
            return None
        return FaceHit(hit, direction, self.colors[face])

    def side(self, normal, along, u, h):
        return self.cast(along * u + UP * h, normal)

    def width(self, along):
        return abs(along.x) * self.size.x + abs(along.y) * self.size.y

    def side_patch(self, normal, along, u, h, width, height, alignment=0.94):
        center = self.side(normal, along, u, h)
        if not center or center.normal.dot(normal) < alignment:
            return None
        for du, dh in [(-width, -height), (-width, height), (width, -height), (width, height)]:
            edge = self.side(normal, along, u + du * .5, h + dh * .5)
            if not edge or edge.normal.dot(normal) < alignment:
                return None
            if abs((edge.point - center.point).dot(normal)) > 0.0022:
                return None
            if max(abs(a - b) for a, b in zip(edge.color, center.color)) > 0.065:
                return None
        return center


class Detail:
    def __init__(self, seed):
        self.random = Random(seed)
        self.vertices = []
        self.faces = []
        self.finishes = []
        self.colors = []

    def add(self, points, faces, finish, color):
        offset = len(self.vertices)
        self.vertices.extend(points)
        face_count = len(faces)
        self.faces.extend(tuple(index + offset for index in face) for face in faces)
        self.finishes.extend([finish] * face_count)
        self.colors.extend([(*color, 1.0)] * face_count)

    def slab(self, point, tangent, vertical, normal, width, height, depth, finish, color):
        # The exposed cap sits above the original surface. The back is buried.
        hx, hy = tangent * (width * .5), vertical * (height * .5)
        inset = min(width, height) * .12
        sx, sy = tangent * (width * .5 - inset), vertical * (height * .5 - inset)
        bottom = point - normal * (depth * .24)
        shoulder = point + normal * (depth * .67)
        top = point + normal * depth
        vertices = [bottom - hx - hy, bottom + hx - hy, bottom + hx + hy, bottom - hx + hy,
                    shoulder - hx - hy, shoulder + hx - hy, shoulder + hx + hy, shoulder - hx + hy,
                    top - sx - sy, top + sx - sy, top + sx + sy, top - sx + sy]
        faces = [(8, 9, 10, 11)]
        for index in range(4):
            other = (index + 1) % 4
            faces.append((index, other, other + 4, index + 4))
            faces.append((index + 4, other + 4, other + 8, index + 8))
        if tangent.cross(vertical).dot(normal) < 0:
            faces = [face[::-1] for face in faces]
        self.add(vertices, faces, finish, color)

    def fastener(self, point, normal, radius, depth, color=ZINC):
        axis = normal.cross(UP)
        if axis.length < .01:
            axis = normal.cross(Vector((1, 0, 0)))
        tangent = axis.normalized()
        other = normal.cross(tangent)
        ring = [(cos(step * pi / 3) * tangent + sin(step * pi / 3) * other) for step in range(6)]
        vertices = [point + delta * radius - normal * depth * .16 for delta in ring]
        vertices += [point + delta * radius * .86 + normal * depth for delta in ring]
        faces = [(6, 7, 8, 9, 10, 11)]
        faces += [(i, (i + 1) % 6, (i + 1) % 6 + 6, i + 6) for i in range(6)]
        self.add(vertices, faces, "Painted iron", color)

    def leaf(self, point, normal, length, tone):
        side = normal.cross(UP)
        if side.length < .04:
            side = Vector((1, 0, 0))
        side = side.normalized()
        edge = normal.cross(side)
        angle = self.random.uniform(-pi, pi)
        tangent = side * cos(angle) + edge * sin(angle)
        stem = normal.cross(tangent)
        points = [
            point - stem * length * .65,
            point + normal * length * .24 + tangent * length * .31,
            point + normal * length * .32 + stem * length * .55,
            point + normal * length * .16 - tangent * length * .28,
            point + normal * length * .43,
        ]
        self.add(points, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], "Leaves", tone)

    def export(self, label, materials):
        mesh = bpy.data.meshes.new(label)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        for item in materials.values():
            mesh.materials.append(item)
        materials_index = {name: index for index, name in enumerate(materials)}
        colors = mesh.color_attributes.new(name="Finish", type="BYTE_COLOR", domain="CORNER")
        for poly, finish, tone in zip(mesh.polygons, self.finishes, self.colors):
            poly.material_index = materials_index[finish]
            for loop in poly.loop_indices:
                colors.data[loop].color = tone
        obj = bpy.data.objects.new(label, mesh)
        bpy.context.collection.objects.link(obj)


def facade(model, detail, family):
    wood = family in {"house", "casinha", "kiosk"}
    use_glazing_bars = family == "glass"
    for normal, along in PLANES:
        width = model.width(along)
        height = model.size.z
        if width < .10 or height < .12:
            continue
        columns = min(14, max(4, round(width / (.089 if wood else .071))))
        courses = min(22, max(5, round(height / (.030 if wood else .027))))
        pitch = width / columns
        rise = height / courses
        for row in range(1, courses - 1):
            h = (row + .5) * rise
            for column in range(columns):
                u = (column + .5 + (.44 if row % 2 and not wood else 0)) * pitch - width / 2
                if abs(u) > width / 2 - pitch * .35:
                    continue
                if use_glazing_bars or detail.random.random() < (.24 if wood else .34):
                    continue
                hit = model.side_patch(normal, along, u, h, pitch * .82, rise * .73)
                if not hit:
                    continue
                red, green, blue = hit.color
                if max(hit.color) < 0.11 or (blue > red * 1.35 and blue > green * 1.08):
                    continue
                tone = tint(hit.color, detail.random.uniform(.82, 1.12))
                detail.slab(hit.point, along, UP, normal, pitch * .94, rise * .84, .0018 if wood else .0023,
                            "Wood" if wood else "Masonry", tone)
        # Small sills and lintels sit on exposed facade planes, including inset glazing.
        for row in range(3, 15):
            height_at = height * row / 16
            for step in range(1, 13):
                u = width * (step / 14 - .5)
                glass = model.side(normal, along, u, height_at)
                base = model.side(normal, along, u, height_at - height / 29)
                if not glass or not base or glass.normal.dot(normal) < .93 or base.normal.dot(normal) < .92:
                    continue
                if sum(glass.color) > sum(base.color) * .57 or sum(base.color) < .42:
                    continue
                if (base.point - glass.point).dot(normal) > .026:
                    continue
                sill = model.side_patch(normal, along, u, height_at - height / 29, width * .054, height * .014)
                if sill:
                    detail.slab(sill.point, along, UP, normal, width * .066, max(.003, height * .014), .004,
                                "Masonry", tint(base.color, .67))


def roof_tiles(model, detail):
    sx, sy, sz = model.size
    cols = min(22, max(4, round(sx / .044)))
    rows = min(22, max(4, round(sy / .044)))
    dx, dy = sx / cols, sy / rows
    for row in range(rows):
        for column in range(cols):
            x = (column + (.50 if row % 2 else .82)) * dx - sx / 2
            y = (row + .5) * dy - sy / 2
            middle = model.cast(Vector((x, y, sz / 2)), UP)
            if not middle or not .38 < middle.normal.z < .95 or middle.point.z < sz * .58:
                continue
            neighbors = [model.cast(Vector((x + dx * sxn * .4, y + dy * syn * .4, sz / 2)), UP)
                         for sxn, syn in [(-1, -1), (-1, 1), (1, -1), (1, 1)]]
            if any(not hit or hit.normal.dot(middle.normal) < .98 or
                   abs((hit.point - middle.point).dot(middle.normal)) > .0015 or
                   max(abs(a - b) for a, b in zip(hit.color, middle.color)) > .07 for hit in neighbors):
                continue
            n = middle.normal
            tangent = Vector((1, 0, -n.x / n.z)).normalized()
            slope = n.cross(tangent)
            detail.slab(middle.point, tangent, slope, n, dx * .94, dy * .97 / max(n.z, .68),
                        .0019, "Masonry", tint(middle.color, detail.random.uniform(.77, 1.12)))


def curved_trim(model, detail):
    height = model.size.z
    for rung in (.18, .28, .44, .58, .70, .79, .87):
        h = height * rung
        for count in range(18):
            angle = count * pi / 9
            outward = Vector((cos(angle), sin(angle), 0))
            hit = model.cast(UP * h, outward)
            if not hit or hit.normal.dot(outward) < .90:
                continue
            tangent = UP.cross(hit.normal).normalized()
            vertical = hit.normal.cross(tangent)
            radius = (hit.point - UP * h).length
            span = min(.076, radius * .33)
            color = tint(hit.color, .70 if rung in (.18, .79) else .91)
            detail.slab(hit.point, tangent, vertical, hit.normal, span,
                        max(.004, height * .020), .0028, "Painted iron", color)


def panelwork(model, detail, kind):
    long_axis = 0 if model.size.x > model.size.y else 1
    for normal, along in PLANES:
        width = model.width(along)
        height = model.size.z
        if width < .09 or height < .055:
            continue
        if kind == "container":
            for strip in range(1, 20):
                u = width * (strip / 20 - .5)
                for row in range(4):
                    h = height * (.23 + row * .175)
                    hit = model.side_patch(normal, along, u, h, width * .022, height * .155)
                    if hit:
                        detail.slab(hit.point, along, UP, normal, width * .019, height * .172, .0030,
                                    "Painted iron", tint(hit.color, .73 + (strip % 4) * .065))
        else:
            # Break wide painted panels with short pressed seams; stop where the shell curves away.
            for frac in (.23, .52, .74):
                h = height * frac
                for step in range(1, 10):
                    width_at = width / 11
                    u = width * (step / 11 - .5)
                    hit = model.side_patch(normal, along, u, h, width_at * .91, .006)
                    if not hit or sum(hit.color) < .12:
                        continue
                    tone = tint(hit.color, .65 if step % 5 else .72)
                    detail.slab(hit.point, along, UP, normal, width_at * .95, min(.006, height * .015),
                                .0019, "Painted iron", tone)
            side_facing = abs(normal[long_axis]) < .25
            for u_factor in (-.36, -.24, .21, .36):
                for h_factor in (.26, .68) if side_facing else (.39,):
                    hit = model.side(normal, along, width * u_factor, height * h_factor)
                    if hit and hit.normal.dot(normal) > .91:
                        detail.fastener(hit.point, normal, .0036, .0021,
                                        tint(hit.color, .52) if sum(hit.color) > .25 else IRON)


def topwork(model, detail, pattern):
    sx, sy, sz = model.size
    if min(sx, sy) < .012:
        return
    columns = min(16, max(4, round(sx / .047)))
    rows = min(15, max(3, round(sy / .056)))
    dx, dy = sx / columns, sy / rows
    east, north = Vector((1, 0, 0)), Vector((0, 1, 0))
    for row in range(rows):
        for column in range(columns):
            x = (column + .5) * dx - sx * .5
            y = (row + .5) * dy - sy * .5
            hit = model.cast(Vector((x, y, sz / 2)), UP)
            if not hit or hit.normal.z < .96:
                continue
            if pattern == "turf":
                # Delicate clusters replace some flat grass pixels with blades.
                if detail.random.random() < .40:
                    continue
                for tuft in range(3):
                    dot = hit.point + Vector((detail.random.uniform(-.010, .010), detail.random.uniform(-.010, .010), 0))
                    detail.leaf(dot, UP, detail.random.uniform(.008, .015), tint(hit.color, .68 + tuft * .16))
                continue
            corners = [model.cast(Vector((x + dx * x_sign * .43, y + dy * y_sign * .42, sz / 2)), UP)
                       for x_sign, y_sign in [(-1,-1), (-1,1), (1,-1), (1,1)]]
            if any(not corner or abs(corner.point.z - hit.point.z) > .0018 or corner.normal.z < .95
                   or max(abs(a - b) for a, b in zip(corner.color, hit.color)) > .075 for corner in corners):
                continue
            tone = tint(hit.color, detail.random.uniform(.82, 1.10))
            stock = "Wood" if pattern == "timber" else "Masonry"
            detail.slab(hit.point, east, north, UP, dx * .93, dy * .89, .0028, stock, tone)
            if pattern == "timber" and (column + row) % 3 == 0:
                detail.fastener(hit.point + UP * .0025 - east * dx * .33, UP, .0025, .0014, BRONZE)


def branches(model, detail):
    band = model.size.z
    for normal, along in PLANES:
        width = model.width(along)
        for _ in range(45):
            u = detail.random.uniform(-width * .46, width * .46)
            h = detail.random.uniform(band * .42, band * .94)
            hit = model.side(normal, along, u, h)
            if not hit:
                continue
            # Existing leaf colors vary by season. Sample whichever canopy color the mesh uses.
            for _ in range(3):
                root = hit.point + Vector((detail.random.uniform(-.01, .01), detail.random.uniform(-.01, .01),
                                           detail.random.uniform(-.013, .013)))
                detail.leaf(root, hit.normal, detail.random.uniform(.024, .050),
                            tint(hit.color, detail.random.uniform(.68, 1.19)))


def trims(model, detail, finish):
    for normal, along in PLANES:
        width = model.width(along)
        height = model.size.z
        if width < .015 or height < .012:
            continue
        for height_frac in (.15, .36, .61, .84):
            for offset in (-.37, -.18, .10, .31):
                h, u = height * height_frac, width * offset
                span = min(.049, width * .16)
                rise = min(.013, height * .073)
                hit = model.side_patch(normal, along, u, h, span, rise, alignment=.88)
                if not hit:
                    continue
                detail.slab(hit.point, along, UP, normal, span, rise, .0031, finish,
                            tint(hit.color, .73 if height_frac == .15 else .88))
                if finish == "Painted iron":
                    detail.fastener(hit.point + normal * .0024, normal, min(.0030, span * .22), .0018, IRON)


def small_surface_fittings(model, detail):
    # Irregular curved surfaces rarely expose a rectangle. Fit small rounded lugs
    # directly to the visible surface rather than drawing across its silhouette.
    for normal, along in PLANES:
        width = model.width(along)
        for h in (.23, .61, .83):
            for u in (-.24, 0, .24):
                hit = model.side(normal, along, width * u, model.size.z * h)
                if hit:
                    detail.fastener(hit.point, hit.normal, .0038, .0019, tint(hit.color, .67))
    if not detail.vertices:
        largest = []
        for index, indices in enumerate(model.polygons):
            a, b, c = (model.points[i] for i in indices[:3])
            facing = (b - a).cross(c - a)
            if facing.length > .00001:
                largest.append((facing.length, index, (a + b + c) / 3, facing.normalized()))
        for _, index, center, normal in sorted(largest, key=lambda face: face[0], reverse=True)[:12]:
            detail.fastener(center, normal, .0042, .0023, tint(model.colors[index], .74))


def detail_asset(name, model):
    detail = Detail(name)
    prefix = name.split("-")[0]
    family = next((key for key, members in FAMILIES.items() if prefix in members), "furniture")
    if family == "architecture":
        facade(model, detail, "glass" if name == "building-glass-tower" else prefix)
        trims(model, detail, "Masonry")
        if prefix in {"house", "casinha", "kiosk", "shop"}:
            roof_tiles(model, detail)
    elif prefix in {"farol", "barrel", "buoy", "fountain"}:
        curved_trim(model, detail)
        trims(model, detail, "Masonry" if prefix in {"farol", "fountain"} else "Painted iron")
    elif family in {"vehicles", "sheet-metal"}:
        panelwork(model, detail, prefix)
        trims(model, detail, "Painted iron")
    elif family == "decks":
        topwork(model, detail, "stone" if prefix in {"overpass", "station", "subway", "yard"} else "timber")
        trims(model, detail, "Painted iron")
    elif family == "wood":
        topwork(model, detail, "stone" if "concrete" in name else "timber")
        trims(model, detail, "Wood")
    elif family == "foliage" or name == "sidewalk-tree":
        if prefix == "lawn":
            topwork(model, detail, "turf")
        else:
            branches(model, detail)
    else:
        trims(model, detail, "Masonry" if prefix in {"fountain", "planter", "estatua", "farol"} else "Painted iron")
    if len(detail.faces) < 10:
        small_surface_fittings(model, detail)
    return detail


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    materials = {label: material(label, *values) for label, values in FINISHES.items()}
    inputs = sorted((ROOT / "assets/neighborhood").glob("*.glb"))
    inputs.append(ROOT / "assets/streetscape/sidewalk-tree.glb")
    for path in inputs:
        existing = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(path))
        imports = set(bpy.data.objects) - existing
        bpy.context.view_layer.update()
        model = Model(sorted(imports, key=lambda item: item.name))
        detail = detail_asset(path.stem, model)
        if not detail.faces:
            raise ValueError(f"No detail produced for {path.name}")
        for imported in sorted(imports, key=lambda item: len(item.children)):
            bpy.data.objects.remove(imported, do_unlink=True)
        detail.export(path.stem, materials)
        bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
        print(f"{path.stem}: {len(detail.faces)} faces", flush=True)
    bpy.ops.export_scene.gltf(filepath=str(ROOT / "assets/structures/ward-details.glb"), export_format="GLB",
                             export_cameras=False, export_lights=False, export_animations=False,
                             export_yup=True)


main()
