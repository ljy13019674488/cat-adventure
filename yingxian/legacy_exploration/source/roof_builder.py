"""Octagonal, curved timber-pagoda roofs for Blender 4.5+.

All coordinates are metres, Z-up.  Eight face normals point along k*pi/4;
the south face therefore faces -Y.  Dimensions are apothems (centre to
straight side), not vertex radii.  This is a visual reconstruction module,
not a joinery or measured conservation model.

The inner opening is intentionally preserved.  Objects are consolidated
by function, so six roofs do not produce thousands of Blender objects.
The output prefixes ``roof_`` / ``tile_`` support the Godot structure view.
"""

import math
import bpy
from mathutils import Vector


_TAN = math.tan(math.pi / 8.0)


class _Mesh:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.materials = []

    def vertex(self, xyz):
        self.vertices.append(tuple(xyz))
        return len(self.vertices) - 1

    def face(self, indices, material=0):
        self.faces.append(tuple(indices))
        self.materials.append(material)

    def object(self, name, materials, collection, smooth=False):
        if not self.faces:
            return None
        mesh = bpy.data.meshes.new(name + "_mesh")
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.materials.clear()
        for material in materials:
            mesh.materials.append(material)
        mesh.update()
        # Export-safe metre-scale box UVs.  They work with PBR image textures
        # without relying on Blender-only Generated texture coordinates.
        uv = mesh.uv_layers.new(name="UVMap")
        for polygon in mesh.polygons:
            dominant = max(range(3), key=lambda axis: abs(polygon.normal[axis]))
            axes = ((1, 2), (0, 2), (0, 1))[dominant]
            for loop_index in polygon.loop_indices:
                co = mesh.vertices[mesh.loops[loop_index].vertex_index].co
                uv.data[loop_index].uv = (co[axes[0]], co[axes[1]])
        obj = bpy.data.objects.new(name, mesh)
        collection.objects.link(obj)
        for polygon, material in zip(mesh.polygons, self.materials):
            polygon.material_index = min(material, len(materials) - 1)
            polygon.use_smooth = smooth
        obj["roof_visual_reconstruction"] = True
        obj["triangle_count"] = sum(len(face) - 2 for face in self.faces)
        return obj


def _tube(mesh, points, radius, sides=6, material=0, cap=True):
    """Closed low-poly tube, batched into an existing mesh."""
    if len(points) < 2:
        return
    rings = []
    for index, point in enumerate(points):
        previous = points[max(0, index - 1)]
        following = points[min(len(points) - 1, index + 1)]
        tangent = (following - previous).normalized()
        reference = Vector((0, 0, 1))
        if abs(tangent.dot(reference)) > 0.92:
            reference = Vector((1, 0, 0))
        across = tangent.cross(reference).normalized()
        normal = tangent.cross(across).normalized()
        rings.append([
            mesh.vertex(point + radius * (
                math.cos(2 * math.pi * k / sides) * across
                + math.sin(2 * math.pi * k / sides) * normal))
            for k in range(sides)
        ])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            nxt = (k + 1) % sides
            mesh.face((a[k], a[nxt], b[nxt], b[k]), material)
    if cap:
        mesh.face(tuple(reversed(rings[0])), material)
        mesh.face(rings[-1], material)


def build_roof(name, outer_apothem, inner_apothem, eave_z, rise,
               mats, collection):
    """Build one annular octagonal roof and return its five mesh objects.

    ``eave_z`` is the straight-edge midpoint height; corners rise gently.
    ``rise`` is the inner edge's height above that midpoint.  To create
    the top pyramidal roof, use a small inner_apothem (e.g. 0.8 m) beneath
    the finial.  Valid ``mats`` keys: tile, tile_alt, wood, trim.
    """
    outer = float(outer_apothem)
    inner = float(inner_apothem)
    rise = float(rise)
    if not (outer > inner > 0.0 and rise > 0.0):
        raise ValueError("Roof requires outer_apothem > inner_apothem > 0 and rise > 0")
    if collection is None:
        collection = bpy.context.scene.collection
    tile = mats["tile"]
    alternate = mats.get("tile_alt", tile)
    wood = mats["wood"]
    trim = mats.get("trim", wood)

    span = outer - inner
    # At most 8*32*12 cover-rib sections per roof.  Smaller upper roofs
    # naturally receive fewer strips.  Curvature is geometric, not a normal map.
    tile_count = max(12, min(32, round(2.0 * outer * _TAN / 0.43)))
    rows = max(8, min(14, math.ceil(span / 0.52)))
    surface_width = tile_count
    cover_steps = max(8, min(12, rows))
    thickness = 0.15
    uplift = max(0.32, min(0.72, outer * 0.043))
    shell = _Mesh()
    covers = _Mesh()
    ends = _Mesh()
    rafters = _Mesh()
    hips = _Mesh()

    def point(face, t, u):
        angle = face * math.pi / 4.0
        normal = Vector((math.cos(angle), math.sin(angle), 0.0))
        across = Vector((-math.sin(angle), math.cos(angle), 0.0))
        apothem = inner + span * t
        clipped_t = min(1.0, max(0.0, t))
        z = (float(eave_z)
             + rise * (1.0 - clipped_t) ** 1.5
             + uplift * abs(u) ** 5.0 * clipped_t ** 3.0)
        return apothem * (normal + u * _TAN * across) + Vector((0, 0, z))

    def frame(face, t, u):
        p = point(face, t, u)
        dt = point(face, min(1.0, t + 0.001), u) - point(face, max(0.0, t - 0.001), u)
        du = point(face, t, min(1.0, u + 0.001)) - point(face, t, max(-1.0, u - 0.001))
        across = du.normalized()
        outward = dt.normalized()
        normal = outward.cross(across).normalized()
        return p, outward, across, normal

    for face in range(8):
        top_grid = []
        bottom_grid = []
        for row in range(rows + 1):
            t = row / rows
            top_row, bottom_row = [], []
            for column in range(surface_width + 1):
                u = -1.0 + 2.0 * column / surface_width
                p = point(face, t, u)
                top_row.append(shell.vertex(p))
                bottom_row.append(shell.vertex(p - Vector((0, 0, thickness))))
            top_grid.append(top_row)
            bottom_grid.append(bottom_row)
        for row in range(rows):
            for column in range(surface_width):
                # Stable subtle weather variation; never random on rebuild.
                material = 1 if (face * 17 + column * 11 + row * 7) % 13 < 3 else 0
                shell.face((top_grid[row][column], top_grid[row + 1][column],
                            top_grid[row + 1][column + 1], top_grid[row][column + 1]), material)
                shell.face((bottom_grid[row][column + 1], bottom_grid[row + 1][column + 1],
                            bottom_grid[row + 1][column], bottom_grid[row][column]), 2)
        # Front and inner fascias close the roof's thickness, not its centre.
        for column in range(surface_width):
            shell.face((top_grid[-1][column], bottom_grid[-1][column],
                        bottom_grid[-1][column + 1], top_grid[-1][column + 1]), 3)
            shell.face((top_grid[0][column + 1], bottom_grid[0][column + 1],
                        bottom_grid[0][column], top_grid[0][column]), 2)

        for column in range(tile_count):
            u = -1.0 + 2.0 * (column + 0.5) / tile_count
            cover_radius = min(0.105, outer * _TAN / tile_count * 0.56)
            cover_rings = []
            for step in range(cover_steps + 1):
                t = step / cover_steps
                p, outward, across, normal = frame(face, t, u)
                # Tile strips fan gently towards the eaves.  Three arc facets
                # distinguish traditional barrel cover tiles from flat panels.
                radial_scale = 0.48 + 0.52 * (inner + span * t) / outer
                radius = cover_radius * radial_scale
                p += normal * 0.018
                cover_rings.append([
                    covers.vertex(p + radius * (
                        math.cos(math.pi * k / 3) * across
                        + math.sin(math.pi * k / 3) * normal))
                    for k in range(4)
                ])
            for step, (a, b) in enumerate(zip(cover_rings, cover_rings[1:])):
                material = int((column + step + face * 3) % 11 == 0)
                for k in range(3):
                    # Reversed to keep normals outward on the half cylinder.
                    covers.face((a[k + 1], b[k + 1], b[k], a[k]), material)

            # Modest circular tile-end discs, in the eave-facing plane.
            p, outward, across, normal = frame(face, 1.0, u)
            centre = p + normal * 0.015 + outward * 0.035
            end_radius = cover_radius * 1.13
            centre_index = ends.vertex(centre + outward * 0.014)
            circle = [ends.vertex(centre + end_radius * (
                math.cos(2 * math.pi * k / 8) * across
                + math.sin(2 * math.pi * k / 8) * normal)) for k in range(8)]
            for k in range(8):
                ends.face((centre_index, circle[k], circle[(k + 1) % 8]))

            # Exposed round timber rafter tails, visible from ground level.
            start = point(face, 0.77, u) - Vector((0, 0, 0.24))
            end = point(face, 1.018, u) - Vector((0, 0, 0.24))
            _tube(rafters, [start, end], 0.060, sides=5,
                  material=int(column % 8 == 0))

        # Eight hips lie on the shared facet boundaries.  Only u=+1 is
        # emitted for each face, preventing duplicate overlaid ridge meshes.
        ridge_points = [point(face, step / 16.0, 1.0) + Vector((0, 0, 0.14))
                        for step in range(17)]
        _tube(hips, ridge_points, 0.135, sides=6)
        # An understated upturned end tile; avoid later imperial beast rows.
        final = ridge_points[-1]
        direction = Vector((final.x, final.y, 0)).normalized()
        tip_points = [final - direction * 0.25,
                      final + direction * 0.13 + Vector((0, 0, 0.12)),
                      final + direction * 0.30 + Vector((0, 0, 0.36))]
        _tube(hips, tip_points, 0.11, sides=6)

    objects = [
        shell.object("roof_" + name + "_curved_shell", [tile, alternate, wood, trim], collection),
        covers.object("tile_" + name + "_barrel_courses", [tile, alternate], collection, smooth=True),
        ends.object("tile_" + name + "_eave_discs", [tile], collection),
        rafters.object("roof_" + name + "_rafter_tails", [wood, trim], collection),
        hips.object("roof_" + name + "_eight_hips", [tile], collection, smooth=True),
    ]
    for obj in objects:
        obj["outer_apothem_m"] = outer
        obj["inner_apothem_m"] = inner
        obj["eave_midpoint_z_m"] = float(eave_z)
        obj["estimated_not_measured"] = True
    return objects
